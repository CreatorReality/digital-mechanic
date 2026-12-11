// Smoke-тест каркаса: приложение стартует без инициализированных сервисов
// и показывает главный экран с подсказками (все сервисы деградируют мягко).
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_mechanic/main.dart';

void main() {
  testWidgets('Приложение запускается и показывает главный экран',
      (tester) async {
    await tester.pumpWidget(const DigitalMechanicApp());
    await tester.pumpAndSettle();

    // Главный экран содержит название приложения.
    expect(find.text('Цифровой Механик'), findsWidgets);
    // Нижняя навигация содержит вкладку «Ассистент».
    expect(find.text('Ассистент'), findsOneWidget);
    // Вкладка «Двигатели» тоже на месте.
    expect(find.text('Двигатели'), findsOneWidget);
  });
}
