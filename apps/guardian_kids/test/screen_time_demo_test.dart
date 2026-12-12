import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_kids/app.dart';

void main() {
  testWidgets('abre a demo de tempo de tela pelo menu do Kids', (tester) async {
    await tester.pumpWidget(const GuardianApp());
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Meu tempo de tela'));
    await tester.pumpAndSettle();

    expect(find.text('Demonstração · Dados fictícios'), findsOneWidget);
    expect(find.text('Roblox'), findsOneWidget);
    expect(find.text('1 h 15 min'), findsOneWidget);
  });
}
