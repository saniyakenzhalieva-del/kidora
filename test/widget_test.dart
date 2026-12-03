import 'package:balahelp/features/assistant/data/ai_assistant.dart';
import 'package:balahelp/features/tracker/data/mock_tracker_repository.dart';
import 'package:balahelp/features/tracker/data/models/tracker_models.dart';
import 'package:balahelp/features/tracker/data/tracker_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MockTrackerRepository', () {
    late MockTrackerRepository repo;

    setUp(
      () =>
          repo = MockTrackerRepository(tick: const Duration(milliseconds: 10)),
    );
    tearDown(() => repo.dispose());

    test('initial day: child in park, route and history present', () {
      final s = repo.current;
      expect(s.currentZone?.id, 'park');
      expect(s.route.length, greaterThan(50));
      expect(s.visits.last.isOngoing, isTrue);
      expect(s.vitalsHistory, isNotEmpty);
      expect(s.distanceToday, greaterThan(500));
    });

    test('SOS scenario raises alert and flag', () {
      repo.runScenario(DemoScenario.sos);
      expect(repo.current.sosActive, isTrue);
      expect(repo.current.alerts.first.type, AlertType.sos);
      repo.resolveSos();
      expect(repo.current.sosActive, isFalse);
    });

    test('leaving zone eventually produces zoneExit alert', () async {
      repo.runScenario(DemoScenario.leaveZone);
      final s = await repo.watch().firstWhere((s) => s.currentZone == null);
      expect(s.alerts.first.type, AlertType.zoneExit);
      expect(s.visits.last.title, 'Вне безопасных зон');
    });

    test('fever scenario produces fever alert', () async {
      repo.runScenario(DemoScenario.fever);
      final s = await repo.watch().firstWhere((s) => s.vitals.hasFever);
      expect(s.alerts.any((a) => a.type == AlertType.fever), isTrue);
    });
  });

  group('MockAiAssistant', () {
    const ai = MockAiAssistant(latency: Duration.zero);
    final repo = MockTrackerRepository();
    tearDownAll(repo.dispose);

    test('answers location question with current zone', () async {
      final a = await ai.reply('Где она сейчас?', repo.current);
      expect(a, contains('Парк «Арай»'));
    });

    test('summary request is not mistaken for route', () async {
      final a = await ai.reply('Сводка за день', repo.current);
      expect(a, contains('шагов'));
    });

    test('route lists visits', () async {
      final a = await ai.reply('Куда ходила сегодня?', repo.current);
      expect(a, contains('Детский сад «Балапан»'));
    });
  });
}
