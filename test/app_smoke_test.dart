import 'package:balahelp/app/di.dart';
import 'package:balahelp/core/widgets/app_card.dart';
import 'package:balahelp/features/assistant/assistant_page.dart';
import 'package:balahelp/features/assistant/cubit/assistant_cubit.dart';
import 'package:balahelp/main.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  setUp(() => setupDependencies(tokenStorage: MemoryTokenStorage()));

  for (final size in const [Size(375, 812), Size(820, 1180)]) {
    testWidgets('all tabs render without layout errors at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const KidoraApp());
      await tester.pump(const Duration(milliseconds: 300));

      // Без токенов — единый экран входа; заходим в демо.
      expect(find.text('Родитель'), findsOneWidget);
      expect(find.text('Ребёнок'), findsOneWidget);
      expect(find.text('Логин'), findsOneWidget);
      // Подписи переключателя ролей — по центру по вертикали.
      final label = find.text('Родитель');
      final track = find
          .ancestor(of: label, matching: find.byType(Stack))
          .first;
      expect(
        (tester.getCenter(label).dy - tester.getCenter(track).dy).abs(),
        lessThan(2),
      );
      await tester.tap(find.text('Демо без регистрации'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Айлин'), findsOneWidget);

      await tester.tap(find.text('Карта').last);
      await tester.pump(const Duration(milliseconds: 400));
      // Плашка места сверху карты не должна растягиваться на весь экран.
      final chip = find.ancestor(
        of: find.textContaining('±'),
        matching: find.byType(AppCard),
      );
      expect(tester.getSize(chip.first).height, lessThan(100));

      for (final tab in ['Здоровье', 'AI']) {
        await tester.tap(find.text(tab).last);
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tester.tap(find.text('Где она сейчас?'));
      await tester.pump(const Duration(seconds: 1));
      final chat = tester
          .element(find.byType(AssistantPage))
          .read<AssistantCubit>()
          .state;
      expect(chat.messages.length, 3);
      expect(chat.messages.last.text, contains('Парк'));

      await tester.tap(find.text('Главная').last);
      await tester.pump(const Duration(milliseconds: 400));

      // Экран входа во всех режимах тоже без переполнений.
      await tester.tap(find.byTooltip('Выйти из демо'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Зарегистрироваться'));
      await tester.pumpAndSettle();
      expect(find.text('Ваше имя (необязательно)'), findsOneWidget);
      expect(find.text('Ваш телефон (необязательно)'), findsOneWidget);
      expect(find.text('Создать аккаунт'), findsOneWidget);

      await tester.tap(find.text('Ребёнок'));
      await tester.pumpAndSettle();
      expect(find.text('Код подключения'), findsOneWidget);
      expect(find.text('Логин'), findsNothing);
      // Неполный код не уходит на сервер.
      await tester.enterText(find.byType(TextField), '12a3');
      await tester.tap(find.text('Подключить'));
      await tester.pumpAndSettle();
      expect(find.text('Код состоит из 6 цифр'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // буквы отфильтрованы
      expect(find.text('a'), findsNothing);

      // Останавливаем таймер мок-кулона.
      await tester.pumpWidget(const SizedBox());
      await sl.reset();
    });
  }
}
