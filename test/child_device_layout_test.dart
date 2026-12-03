import 'package:balahelp/core/theme/app_theme.dart';
import 'package:balahelp/features/child_device/cubit/child_device_cubit.dart';
import 'package:balahelp/features/child_device/pages/child_device_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (width, scale) in const [
    (320.0, 1.0),
    (375.0, 1.3),
    (430.0, 1.6),
  ]) {
    testWidgets('плитки сообщений без переполнения: $width px, шрифт ×$scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 900),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: QuickMessages(
                  state: ChildDeviceState(
                    lastCheckin: 'pickup',
                    lastCheckinAt: DateTime(2026, 12, 3, 17, 24),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Отправлено в 17:24'), findsOneWidget);
      // Плитки одного ряда — одной высоты.
      final late = tester.getSize(
        find.ancestor(
          of: find.text('Задерживаюсь'),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final pickup = tester.getSize(
        find.ancestor(
          of: find.text('Забери меня'),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(late.height, pickup.height);
    });
  }
}
