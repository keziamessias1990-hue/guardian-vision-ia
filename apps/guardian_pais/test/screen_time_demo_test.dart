import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_pais/app.dart';

void main() {
  testWidgets('mostra a demo do Pais e alterna o período', (tester) async {
    await tester.pumpWidget(const GuardianApp());
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Tempo de tela'));
    await tester.pumpAndSettle();

    expect(find.text('Demonstração · Dados fictícios'), findsOneWidget);
    expect(find.text('1 h 15 min'), findsOneWidget);
    await tester.tap(find.text('Últimos 7 dias'));
    await tester.pumpAndSettle();
    expect(find.text('7 h'), findsOneWidget);
  });
}
