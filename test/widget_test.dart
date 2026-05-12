import 'package:finanzas_amigables/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('logs in and shows the finance dashboard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FinanzasApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Iniciar sesion'), findsOneWidget);
    await tester.tap(find.text('Entrar'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Restablece tu contraseña'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'nuevaClave123');
    await tester.enterText(find.byType(TextField).at(1), 'nuevaClave123');
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Finanzas\nAmigables'), findsOneWidget);
    expect(find.text('Volver a vista anterior'), findsOneWidget);
    expect(find.text('PRESUPUESTO PERSONAL · LIQUID GLASS'), findsOneWidget);
  });

  test('parses pasted Excel-style rows', () {
    final months = parseFinanceCsv('''
Mes\tIngresos\tGastos fijos\tGastos variables\tAhorro planeado
Enero\t\$1.200.000\t500000\t250000\t100000
''');

    expect(months.single.month, 'Enero');
    expect(months.single.income, 1200000);
    expect(months.single.freeMoney, 350000);
  });

  test('parses workbook sections named sueldos and gastos', () {
    final months = parseFinanceInput('''
sueldos
Mes\tValor
Enero\t3000000
Enero\t1200000
gastos
Mes\tValor
Enero\t900000
Enero\t100000
''');

    expect(months.single.income, 4200000);
    expect(months.single.expenses, 1000000);
    expect(months.single.freeMoney, 3200000);
  });
}
