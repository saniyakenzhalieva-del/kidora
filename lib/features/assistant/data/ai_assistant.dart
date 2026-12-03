import '../../../core/utils/formatters.dart';
import '../../tracker/data/models/tracker_models.dart';

/// Контракт AI-помощника. В проде — запрос к LLM с контекстом из данных кулона.
abstract interface class AiAssistant {
  Future<String> reply(String question, TrackerSnapshot context);

  String dailySummary(TrackerSnapshot context);
}

/// Мок: распознаёт намерение по ключевым словам и собирает ответ из живых данных.
class MockAiAssistant implements AiAssistant {
  const MockAiAssistant({this.latency = const Duration(milliseconds: 900)});

  final Duration latency;

  @override
  Future<String> reply(String question, TrackerSnapshot s) async {
    await Future<void>.delayed(latency);
    final q = question.toLowerCase();
    bool has(List<String> words) => words.any(q.contains);

    if (has([
      'sos',
      'тревог',
      'опасн',
      'безопас',
      'всё хорошо',
      'все хорошо',
      'в порядке',
    ])) {
      return _safety(s);
    }
    if (has(['итог', 'сводк', 'отчёт', 'отчет', 'расскажи'])) {
      return dailySummary(s);
    }
    if (has(['где', 'место', 'находит', 'сейчас'])) return _where(s);
    if (has(['температур', 'жар', 'болеет', 'заболел', 'градус', 'здоров'])) {
      return _temperature(s);
    }
    if (has([
      'маршрут',
      'ходил',
      'была',
      'был ',
      'куда',
      'путь',
      'день',
      'сегодня',
    ])) {
      return _route(s);
    }
    if (has(['пульс', 'сердц'])) return _heart(s);
    if (has(['шаг', 'актив', 'двига', 'гуля'])) return _activity(s);
    if (has(['заряд', 'батаре', 'кулон', 'устройств'])) return _device(s);

    return 'Я вижу данные кулона ${s.child.name}: местоположение, маршрут, температуру, '
        'пульс и активность. Спросите, например: «Где сейчас ${s.child.name}?» '
        'или «Как температура за день?»';
  }

  @override
  String dailySummary(TrackerSnapshot s) {
    final name = s.child.name;
    final temps = s.vitalsHistory.map((e) => e.temperature);
    final maxT = temps.isEmpty
        ? s.vitals.temperature
        : temps.reduce((a, b) => a > b ? a : b);
    final schoolVisit = s.visits
        .where((v) => v.zone?.kind == ZoneKind.school)
        .firstOrNull;
    final buf = StringBuffer();

    if (s.sosActive) {
      buf.write('Внимание: активен сигнал SOS. ');
    }
    if (schoolVisit != null) {
      buf.write(
        '$name провела в детском саду ${formatDuration(schoolVisit.durationAt(s.updatedAt))}. ',
      );
    }
    buf.write('Сейчас: ${s.placeLabel}. ');
    buf.write(
      'За день ${formatSteps(s.vitals.steps)} шагов и ${formatDistance(s.distanceToday)} пути. ',
    );
    if (s.vitals.hasFever) {
      buf.write(
        'Температура повышена — ${formatTemp(s.vitals.temperature)}, стоит проверить самочувствие.',
      );
    } else {
      buf.write('Температура в норме, максимум за день ${formatTemp(maxT)}.');
    }
    return buf.toString();
  }

  String _where(TrackerSnapshot s) {
    final v = s.visits.last;
    final since =
        'с ${formatTime(v.start)} (${formatDuration(v.durationAt(s.updatedAt))})';
    if (s.currentZone == null) {
      return '${s.child.name} сейчас вне безопасных зон $since. '
          'Точность GPS около ${s.accuracy.round()} м, данные обновлены ${formatAgo(s.updatedAt)}. '
          'Откройте карту, чтобы увидеть точку и направление движения.';
    }
    return '${s.child.name} сейчас в зоне «${s.currentZone!.name}» $since. '
        '${s.vitals.activity.label}, точность GPS около ${s.accuracy.round()} м.';
  }

  String _temperature(TrackerSnapshot s) {
    final h = s.vitalsHistory;
    final maxS = h.reduce((a, b) => a.temperature >= b.temperature ? a : b);
    final minS = h.reduce((a, b) => a.temperature <= b.temperature ? a : b);
    final now = formatTemp(s.vitals.temperature);
    if (s.vitals.hasFever) {
      return 'Температура повышена: $now. Кулон измеряет температуру кожи, поэтому '
          'рекомендую перепроверить обычным термометром и связаться с воспитателем. '
          'Я пришлю уведомление, если она продолжит расти.';
    }
    return 'Сейчас $now — в норме. За день: от ${formatTemp(minS.temperature)} '
        '(${formatTime(minS.time)}) до ${formatTemp(maxS.temperature)} (${formatTime(maxS.time)}). '
        'Резких скачков не было.';
  }

  String _route(TrackerSnapshot s) {
    final lines = s.visits
        .map((v) {
          final end = v.end == null ? 'сейчас' : formatTime(v.end!);
          return '• ${formatTime(v.start)}–$end — ${v.title}';
        })
        .join('\n');
    return 'Маршрут за сегодня (${formatDistance(s.distanceToday)}):\n$lines';
  }

  String _heart(TrackerSnapshot s) {
    final avg =
        s.vitalsHistory.map((e) => e.heartRate).reduce((a, b) => a + b) ~/
        s.vitalsHistory.length;
    return 'Пульс сейчас ${s.vitals.heartRate} уд/мин (${s.vitals.activity.label.toLowerCase()}). '
        'В среднем за день $avg уд/мин — для дошкольника норма примерно 80–120.';
  }

  String _activity(TrackerSnapshot s) {
    return '${s.child.name} прошла ${formatSteps(s.vitals.steps)} шагов '
        '(${formatDistance(s.distanceToday)}). Рекомендуемая норма для дошкольника — '
        'около 10 000 шагов, ${s.vitals.steps >= 10000 ? 'цель выполнена!' : 'осталось ${formatSteps(10000 - s.vitals.steps)}.'}';
  }

  String _device(TrackerSnapshot s) {
    return '${s.child.deviceName}: заряд ${s.device.battery}%, '
        'сигнал ${s.device.signal}/4, ${s.device.isWorn ? 'надет на ребёнке' : 'снят'}. '
        'Последняя синхронизация ${formatAgo(s.device.lastSync)}.';
  }

  String _safety(TrackerSnapshot s) {
    if (s.sosActive) {
      return 'Активен сигнал SOS! ${s.child.name}: ${s.placeLabel}. '
          'Позвоните ребёнку или откройте карту для точного местоположения.';
    }
    final issues = <String>[
      if (s.currentZone == null) 'ребёнок вне безопасных зон',
      if (s.vitals.hasFever) 'повышенная температура',
      if (s.device.battery < 20) 'низкий заряд кулона',
    ];
    if (issues.isEmpty) {
      return 'Всё спокойно: ${s.child.name} в зоне «${s.currentZone!.name}», '
          'температура ${formatTemp(s.vitals.temperature)}, кулон на связи.';
    }
    return 'Обратите внимание: ${issues.join(', ')}.';
  }
}
