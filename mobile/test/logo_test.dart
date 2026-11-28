import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/core/theme.dart';
import 'package:glowup/core/widgets/glow_logo.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('le logo animé se dessine, va au bout et porte le nom de l\'app', (tester) async {
    await tester.pumpWidget(wrap(const GlowLogo(size: 112, animate: true, glow: true)));
    await tester.pump(AppDurations.logoRise ~/ 2);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CustomPaint).last), const Size.square(112));
    expect(find.bySemanticsLabel(AppConfig.appName), findsOneWidget);
  });

  testWidgets('le logo + nom affiche « GlowUp »', (tester) async {
    await tester.pumpWidget(wrap(const GlowLockup()));
    expect(find.text(AppConfig.appName), findsOneWidget);
  });
}
