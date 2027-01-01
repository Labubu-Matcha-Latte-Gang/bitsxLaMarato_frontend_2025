// Turning the phone or resizing the window keeps what was typed.
import 'package:bitsxlamarato_frontend_2025/features/screens/auth/auth_page.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';

// Below 900 px, above it, and above it with a low window.
const _sizes = [Size(915, 412), Size(1440, 900), Size(412, 915)];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
  });

  Future<void> open(WidgetTester tester, AuthTab tab) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: AuthPage(initialTab: tab),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> turn(WidgetTester tester, void Function() check) async {
    for (final size in _sizes) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      check();
    }
  }

  testWidgets('sign-in keeps the typed address', (tester) async {
    await open(tester, AuthTab.login);
    await tester.enterText(find.byType(EditableText).first, 'anna@exemple.cat');
    await turn(
        tester, () => expect(find.text('anna@exemple.cat'), findsOneWidget));
  });

  testWidgets('registration keeps its step and fields', (tester) async {
    await open(tester, AuthTab.register);
    await tester.tap(find.text('Soc metge'));
    await tester.tap(find.text('Continua'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Anna');
    await turn(tester, () {
      expect(find.text('Anna'), findsOneWidget);
      expect(find.text('Registre de metge'), findsOneWidget);
    });
  });
}
