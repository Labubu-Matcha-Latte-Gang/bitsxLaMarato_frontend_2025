// Opens the whole app at an address, in the demo it needs, for tests that walk
// its routes.
import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_data.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_http_client.dart';
import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

/// Around the app, to take its picture.
final appKey = GlobalKey();

/// What an address needs beside its path.
final queries = {
  '/doctor/patient': '?p=${patientKey(DemoData.demoPatientEmail)}',
};

void setWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The demo that [path] needs, answering at once, or no session.
Future<void> useSession(String path) async {
  SharedPreferences.setMockInitialValues({});
  SessionManager.configure(secureStore: InMemorySecureStore());
  ApiService.reset();
  await DemoMode.deactivate();
  await SessionManager.logout();
  final role = path.startsWith('/doctor')
      ? 'doctor'
      : resolveRoute(path, SessionKind.none, respondedToday: false) ==
                  '/auth' &&
              !path.startsWith('/auth')
          ? 'patient'
          : null;
  if (role == null) return;
  await DemoMode.activate(role: role);
  ApiService.setDemoClient(DemoHttpClient(role: role, delay: Duration.zero));
}

/// Lets answers and files arrive without moving the clock on.
Future<void> arrive(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(Duration.zero);
  }
}

Future<AppState> openApp(WidgetTester tester, String address) async {
  final state = AppState();
  addTearDown(state.dispose);
  await tester.pumpWidget(RepaintBoundary(
    key: appKey,
    child: MyApp(appState: state, initialRoute: address),
  ));
  return state;
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

Future<void> steps(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
