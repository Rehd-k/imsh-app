import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imsh/src/core/theme/app_theme.dart';
import 'package:imsh/src/features/splash/widgets/splash_branding.dart';

void main() {
  testWidgets('splash footer shows Powered by VESSELLABS', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: SplashBranding()),
      ),
    );
    await tester.pump();

    expect(find.text('Powered by'), findsOneWidget);
    expect(find.text('VESSELLABS'), findsOneWidget);
  });
}
