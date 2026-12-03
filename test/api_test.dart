import 'dart:convert';
import 'dart:typed_data';

import 'package:balahelp/core/network/api_client.dart';
import 'package:balahelp/core/storage/token_storage.dart';
import 'package:balahelp/core/utils/phone.dart';
import 'package:balahelp/features/auth/data/auth_repository.dart';
import 'package:balahelp/features/child_device/data/location_reporter.dart';
import 'package:balahelp/features/children/data/children_repository.dart';
import 'package:balahelp/features/assistant/cubit/assistant_cubit.dart';
import 'package:balahelp/features/assistant/data/ai_assistant.dart';
import 'package:balahelp/features/tracker/data/api_tracker_repository.dart';
import 'package:balahelp/features/tracker/data/mock_tracker_repository.dart';
import 'package:balahelp/features/tracker/data/models/tracker_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'support/fakes.dart';

typedef Handler = (int, Object?) Function(RequestOptions o);

/// Подменяет HTTP: ответы по ключу "METHOD /path".
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.routes);

  final Map<String, Handler> routes;
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final key = '${o.method} ${o.path}';
    calls.add('$key ${o.headers['Authorization'] ?? ''}'.trim());
    final h = routes[key];
    final (status, json) = h == null
        ? (
            404,
            {
              'error': {'code': 'not_found', 'message': 'nf'},
            },
          )
        : h(o);
    return ResponseBody.fromString(
      jsonEncode(json ?? {}),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient client(FakeAdapter adapter, TokenStorage storage) {
  final api = ApiClient(storage: storage, baseUrl: 'http://test');
  api.dio.httpClientAdapter = adapter;
  return api;
}

Map<String, dynamic> tokens(String access, String refresh) => {
  'token_type': 'Bearer',
  'access_token': access,
  'access_expires_at': '2030-01-01T00:00:00Z',
  'refresh_token': refresh,
  'refresh_expires_at': '2030-01-01T00:00:00Z',
};

void main() {
  group('ApiClient', () {
    test('на 401 один раз обновляет токены и повторяет все запросы', () async {
      final storage = MemoryTokenStorage()
        ..value = const SessionTokens(
          access: 'old',
          refresh: 'r1',
          role: SessionRole.parent,
        );
      var refreshes = 0;
      final adapter = FakeAdapter({
        'GET /v1/me': (o) => o.headers['Authorization'] == 'Bearer new'
            ? (200, {'id': '1', 'login': 'mama', 'name': 'Мама'})
            : (
                401,
                {
                  'error': {'code': 'unauthorized', 'message': 'x'},
                },
              ),
        'POST /v1/auth/refresh': (o) {
          refreshes++;
          expect((o.data as Map)['refresh_token'], 'r1');
          return (200, {'tokens': tokens('new', 'r2'), 'role': 'parent'});
        },
      });
      final api = client(adapter, storage);

      final results = await Future.wait([
        api.get('/v1/me'),
        api.get('/v1/me'),
        api.get('/v1/me'),
      ]);

      expect(results.every((r) => r['name'] == 'Мама'), isTrue);
      expect(refreshes, 1);
      expect(storage.value!.access, 'new');
      expect(storage.value!.refresh, 'r2');
      expect(storage.value!.role, SessionRole.parent);
    });

    test('если refresh отклонён — токены стёрты и сессия завершена', () async {
      final storage = MemoryTokenStorage()
        ..value = const SessionTokens(
          access: 'old',
          refresh: 'r1',
          role: SessionRole.child,
        );
      var expired = false;
      final api = client(
        FakeAdapter({
          'GET /v1/device/me': (_) => (
            401,
            {
              'error': {'code': 'unauthorized', 'message': 'x'},
            },
          ),
          'POST /v1/auth/refresh': (_) => (
            401,
            {
              'error': {
                'code': 'invalid_refresh_token',
                'message': 'Сессия истекла',
              },
            },
          ),
        }),
        storage,
      )..onSessionExpired = () => expired = true;

      await expectLater(
        api.get('/v1/device/me'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(expired, isTrue);
      expect(storage.value, isNull);
    });

    test('ошибка сервера превращается в ApiException с полем', () async {
      final api = client(
        FakeAdapter({
          'POST /v1/auth/register': (_) => (
            422,
            {
              'error': {
                'code': 'validation_error',
                'message': 'Пароль — минимум 8 символов',
                'field': 'password',
              },
            },
          ),
        }),
        MemoryTokenStorage(),
      );
      await expectLater(
        api.post('/v1/auth/register', auth: false, body: {}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.field, 'field', 'password')
              .having((e) => e.message, 'message', contains('8 символов')),
        ),
      );
    });
  });

  group('ApiTrackerRepository', () {
    // Формат ответов — как у kidora_backend.
    final zone = {
      'id': 'z1',
      'name': 'Дом',
      'kind': 'home',
      'lat': 43.2330,
      'lng': 76.8860,
      'radius_m': 100,
    };
    final now = DateTime.now().toUtc();
    String ago(int min) =>
        now.subtract(Duration(minutes: min)).toIso8601String();

    FakeAdapter backend({bool withLocation = true}) => FakeAdapter({
      'GET /v1/children/c1/overview': (_) => (
        200,
        {
          'child': {
            'id': 'c1',
            'name': 'Айлин',
            'birth_date': '2021-04-10',
            'paired': true,
            'device_name': 'Телефон ребёнка',
            'last_location': withLocation
                ? {
                    'lat': 43.2400,
                    'lng': 76.9000,
                    'accuracy_m': 12,
                    'battery': 55,
                    'recorded_at': ago(1),
                  }
                : null,
            'current_zone': null,
            'unread_alerts': 1,
            'sos_active': true,
          },
          'device': {
            'name': 'Телефон ребёнка',
            'battery': 55,
            'online': true,
            'last_seen_at': ago(1),
          },
          'vitals': {
            'temperature': 36.6,
            'heart_rate': 98,
            'steps': 4200,
            'activity': 'walk',
            'is_worn': true,
            'mocked': true,
          },
          'zones': [zone],
          'recent_alerts': [
            {
              'id': 'a2',
              'type': 'sos',
              'title': 'SOS от Айлин',
              'message': 'Нажата тревожная кнопка',
              'created_at': ago(1),
              'read': false,
            },
          ],
        },
      ),
      'GET /v1/children/c1/track': (_) => (
        200,
        {
          'points': [
            {'lat': 43.2331, 'lng': 76.8861, 'recorded_at': ago(30)},
            {'lat': 43.2332, 'lng': 76.8862, 'recorded_at': ago(20)},
            {'lat': 43.2370, 'lng': 76.8950, 'recorded_at': ago(10)},
            {'lat': 43.2400, 'lng': 76.9000, 'recorded_at': ago(1)},
          ],
        },
      ),
      'GET /v1/children/c1/alerts': (_) => (
        200,
        {
          'alerts': [
            {
              'id': 'a1',
              'type': 'zone_exit',
              'title': 'Айлин покинул(а) зону',
              'message': 'Вышел(ла) из зоны «Дом»',
              'created_at': ago(15),
              'read': true,
            },
          ],
        },
      ),
      'GET /v1/children/c1/vitals': (_) => (
        200,
        {
          'temperature': 36.6,
          'heart_rate': 98,
          'history': [
            {'time': ago(30), 'temperature': 36.5, 'heart_rate': 90},
            {'time': ago(15), 'temperature': 36.6, 'heart_rate': 95},
          ],
        },
      ),
    });

    test('собирает снимок из ответов бэкенда', () async {
      final repo = ApiTrackerRepository(
        client(backend(), MemoryTokenStorage()),
        'c1',
      );
      addTearDown(repo.dispose);

      expect(await repo.load(), isTrue);
      final s = repo.current;
      expect(s.child.name, 'Айлин');
      expect(s.child.age, isNotNull);
      expect(s.position, const LatLng(43.24, 76.9));
      expect(s.currentZone, isNull);
      expect(s.placeLabel, 'Вне безопасных зон');
      expect(s.sosActive, isTrue);
      expect(s.device.battery, 55);
      expect(s.vitals.activity, ActivityLevel.walk);
      expect(s.vitalsHistory, hasLength(2));
      expect(s.zones.single.kind, ZoneKind.home);
      expect(s.alerts.map((a) => a.type), [AlertType.sos, AlertType.zoneExit]);
      expect(s.unreadAlerts, 1);
      expect(s.visits.first.title, 'Дом');
      expect(s.visits.last.title, 'Вне безопасных зон');
      expect(s.visits.last.isOngoing, isTrue);
    });

    test('без координат load() возвращает false', () async {
      final repo = ApiTrackerRepository(
        client(backend(withLocation: false), MemoryTokenStorage()),
        'c1',
      );
      addTearDown(repo.dispose);
      expect(await repo.load(), isFalse);
      expect(repo.hasLocation, isFalse);
    });
  });

  test('buildVisits: зона → путь → зона', () {
    final home = SafeZone(
      id: 'h',
      name: 'Дом',
      kind: ZoneKind.home,
      center: const LatLng(43.2330, 76.8860),
      radius: 100,
    );
    final park = SafeZone(
      id: 'p',
      name: 'Парк',
      kind: ZoneKind.park,
      center: const LatLng(43.2415, 76.9062),
      radius: 140,
    );
    final t0 = DateTime(2026, 12, 3, 9);
    TrackPoint p(int min, double lat, double lng) =>
        TrackPoint(t0.add(Duration(minutes: min)), LatLng(lat, lng));

    final visits = buildVisits(
      [
        p(0, 43.2331, 76.8861),
        p(10, 43.2332, 76.8860),
        p(20, 43.2370, 76.8950),
        p(30, 43.2390, 76.9000),
        p(40, 43.2415, 76.9062),
      ],
      [home, park],
      park,
    );

    expect(visits.map((v) => v.title), ['Дом', 'В пути', 'Парк']);
    expect(visits[0].end, t0.add(const Duration(minutes: 20)));
    expect(visits[1].isMoving, isTrue);
    expect(visits[1].distance, greaterThan(400));
    expect(visits[2].isOngoing, isTrue);
  });

  group('AI-помощник через бэкенд', () {
    const parent = SessionTokens(
      access: 'a',
      refresh: 'r',
      role: SessionRole.parent,
    );

    test('отправляет историю диалога и возвращает ответ', () async {
      Map<String, dynamic>? sent;
      final adapter = FakeAdapter({
        'POST /v1/children/c1/assistant': (o) {
          sent = o.data as Map<String, dynamic>;
          return (200, {'reply': '  Айлин в садике.  '});
        },
      });
      final api = client(adapter, MemoryTokenStorage()..value = parent);
      final repo = MockTrackerRepository(tick: const Duration(hours: 1));
      addTearDown(repo.dispose);
      final cubit = AssistantCubit(ApiAiAssistant(api, 'c1'), repo);
      addTearDown(cubit.close);

      await cubit.send('Где она?');
      await cubit.send('А температура?');

      final msgs = (sent!['messages'] as List).cast<Map>();
      // Приветствие не отправляется; последняя реплика — текущий вопрос.
      expect(msgs.map((m) => m['role']), ['user', 'assistant', 'user']);
      expect(msgs.first['content'], 'Где она?');
      expect(msgs.last['content'], 'А температура?');
      expect(cubit.state.messages.last.text, 'Айлин в садике.');
      expect(cubit.state.isTyping, isFalse);
    });

    test('ошибка сервера показывается и не попадает в историю', () async {
      var calls = 0;
      Map<String, dynamic>? sent;
      final adapter = FakeAdapter({
        'POST /v1/children/c1/assistant': (o) {
          calls++;
          sent = o.data as Map<String, dynamic>;
          return calls == 1
              ? (
                  503,
                  {
                    'error': {
                      'code': 'ai_unavailable',
                      'message': 'AI-помощник временно недоступен',
                    },
                  },
                )
              : (200, {'reply': 'Ок'});
        },
      });
      final api = client(adapter, MemoryTokenStorage()..value = parent);
      final repo = MockTrackerRepository(tick: const Duration(hours: 1));
      addTearDown(repo.dispose);
      final cubit = AssistantCubit(ApiAiAssistant(api, 'c1'), repo);
      addTearDown(cubit.close);

      await cubit.send('Где она?');
      final err = cubit.state.messages.last;
      expect(err.isError, isTrue);
      expect(err.text, 'AI-помощник временно недоступен');

      await cubit.send('Повтори');
      final msgs = (sent!['messages'] as List).cast<Map>();
      expect(msgs.map((m) => m['role']), ['user', 'user']);
      expect(cubit.state.messages.last.text, 'Ок');
    });
  });

  group('Телефоны и экран ребёнка', () {
    test('formatPhone и looksLikePhone', () {
      expect(formatPhone('+77011112233'), '+7 701 111 22 33');
      expect(formatPhone('+4915112345678'), '+4915112345678');
      expect(looksLikePhone('8 (701) 111-22-33'), isTrue);
      expect(looksLikePhone('+7 '), isFalse);
    });

    test('номера родителя и ребёнка читаются из ответов', () {
      final parent = ParentUser.fromJson({
        'id': '1',
        'login': 'mama',
        'name': 'Мама',
        'phone': '+77011112233',
      });
      expect(parent.phone, '+77011112233');
      final child = ChildSummary.fromJson({
        'id': 'c1',
        'name': 'Аяжан',
        'paired': true,
        'phone': '+77025556677',
      });
      expect(child.phone, '+77025556677');
      expect(child.pairedAt, isNull);
      final repaired = ChildSummary.fromJson({
        'id': 'c1',
        'name': 'Аяжан',
        'paired': true,
        'paired_at': '2026-12-03T12:00:00Z',
      });
      expect(repaired.pairedAt, DateTime.utc(2026, 12, 3, 12));
      expect(repaired == child, isFalse);
    });

    test('ChildHome: места, текущая зона и кому звонить', () {
      final h = ChildHome.fromJson({
        'zones': [
          {
            'id': 'z1',
            'name': 'Школа',
            'kind': 'school',
            'lat': 43.2,
            'lng': 76.9,
            'radius_m': 150,
          },
          {
            'id': 'z2',
            'name': 'Бассейн',
            'kind': 'pool',
            'lat': 43.3,
            'lng': 76.8,
            'radius_m': 80,
          },
        ],
        'current_zone_id': 'z1',
        'parent': {'name': 'Мама', 'phone': '+77011112233'},
      });
      expect(h.zones.map((z) => z.kind), [ZoneKind.school, ZoneKind.other]);
      expect(h.currentZoneId, 'z1');
      expect(h.parentName, 'Мама');
      expect(h.parentPhone, '+77011112233');

      final empty = ChildHome.fromJson({
        'zones': [],
        'current_zone_id': null,
        'parent': {'name': 'Папа', 'phone': null},
      });
      expect(empty.zones, isEmpty);
      expect(empty.parentPhone, isNull);
    });
  });

  test('по умолчанию приложение ходит на боевой сервер', () {
    expect(resolveBaseUrl(), productionBaseUrl);
    expect(productionBaseUrl, 'http://94.141.234.46:8080');
  });
}
