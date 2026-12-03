import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';

/// Лёгкий линейный график по времени с порогом и подписью осей.
class TimeLineChart extends StatelessWidget {
  const TimeLineChart({
    super.key,
    required this.times,
    required this.values,
    required this.color,
    required this.minY,
    required this.maxY,
    required this.semanticSummary,
    this.threshold,
    this.thresholdLabel,
    this.yLabel,
    this.height = 160,
  });

  final List<DateTime> times;
  final List<double> values;
  final Color color;
  final double minY;
  final double maxY;
  final double? threshold;
  final String? thresholdLabel;
  final String Function(double)? yLabel;
  final String semanticSummary;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticSummary,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _ChartPainter(
              times: times,
              values: values,
              color: color,
              minY: minY,
              maxY: maxY,
              threshold: threshold,
              thresholdLabel: thresholdLabel,
              yLabel: yLabel ?? (v) => v.toStringAsFixed(0),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.times,
    required this.values,
    required this.color,
    required this.minY,
    required this.maxY,
    required this.yLabel,
    this.threshold,
    this.thresholdLabel,
  });

  final List<DateTime> times;
  final List<double> values;
  final Color color;
  final double minY;
  final double maxY;
  final double? threshold;
  final String? thresholdLabel;
  final String Function(double) yLabel;

  static const _left = 34.0;
  static const _bottom = 20.0;
  static const _labelStyle = TextStyle(
    fontSize: 11,
    color: AppColors.textSecondary,
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final chart = Rect.fromLTRB(
      _left,
      6,
      size.width - 4,
      size.height - _bottom,
    );
    final t0 = times.first.millisecondsSinceEpoch.toDouble();
    final t1 = max(times.last.millisecondsSinceEpoch.toDouble(), t0 + 1);

    double x(DateTime t) =>
        chart.left + (t.millisecondsSinceEpoch - t0) / (t1 - t0) * chart.width;
    double y(double v) =>
        chart.bottom -
        ((v.clamp(minY, maxY) - minY) / (maxY - minY)) * chart.height;

    // Сетка + подписи Y
    final grid = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final v = minY + (maxY - minY) * i / 3;
      final yy = y(v);
      canvas.drawLine(Offset(chart.left, yy), Offset(chart.right, yy), grid);
      _text(canvas, yLabel(v), Offset(0, yy - 7), maxWidth: _left - 4);
    }

    // Подписи X: начало, середина, конец
    for (final f in [0.0, 0.5, 1.0]) {
      final t = DateTime.fromMillisecondsSinceEpoch(
        (t0 + (t1 - t0) * f).round(),
      );
      final label = formatTime(t);
      final dx =
          (chart.left + chart.width * f - (f == 0 ? 0 : (f == 1 ? 30 : 15)));
      _text(canvas, label, Offset(dx, chart.bottom + 5));
    }

    // Порог
    if (threshold != null) {
      final yy = y(threshold!);
      final dash = Paint()
        ..color = AppColors.danger.withValues(alpha: 0.7)
        ..strokeWidth = 1.2;
      for (var dx = chart.left; dx < chart.right; dx += 8) {
        canvas.drawLine(
          Offset(dx, yy),
          Offset(min(dx + 4, chart.right), yy),
          dash,
        );
      }
      if (thresholdLabel != null) {
        _text(
          canvas,
          thresholdLabel!,
          Offset(chart.right - 90, yy - 15),
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.danger,
            fontWeight: FontWeight.w600,
          ),
          maxWidth: 90,
          align: TextAlign.right,
        );
      }
    }

    // Линия + заливка
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = Offset(x(times[i]), y(values[i]));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        final prev = Offset(x(times[i - 1]), y(values[i - 1]));
        final midX = (prev.dx + p.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, p.dy, p.dx, p.dy);
      }
    }
    final fill = Path.from(path)
      ..lineTo(x(times.last), chart.bottom)
      ..lineTo(x(times.first), chart.bottom)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
        ).createShader(chart),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Текущая точка
    final last = Offset(x(times.last), y(values.last));
    canvas.drawCircle(last, 6, Paint()..color = Colors.white);
    canvas.drawCircle(last, 4, Paint()..color = color);
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at, {
    TextStyle style = _labelStyle,
    double maxWidth = 60,
    TextAlign align = TextAlign.left,
  }) {
    final tp =
        TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textAlign: align,
        )..layout(
          minWidth: align == TextAlign.right ? maxWidth : 0,
          maxWidth: maxWidth,
        );
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.values != values || old.times != times || old.color != color;
}
