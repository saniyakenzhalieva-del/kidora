import 'dart:convert';
import 'dart:typed_data';

import 'package:balahelp/core/network/api_client.dart';
import 'package:balahelp/core/storage/token_storage.dart';
import 'package:balahelp/features/tracker/data/api_tracker_repository.dart';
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
            ? (200, {'id': '1', 'phone': '+77011112233', 'name': 'Мама'})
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
}
