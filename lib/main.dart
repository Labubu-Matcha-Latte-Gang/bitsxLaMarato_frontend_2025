import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/initialPage/initialPage.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/register/registerLobby.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/login/login.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/micro/mic.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/patient_menu_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/doctor_home_page.dart';
import 'package:bitsxlamarato_frontend_2025/platform/platform.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A screen reader then needs no hidden button first.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();

  SessionManager.registerSessionExpiredCallback(
    NavigationService.redirectToLogin,
  );

  final startLoggedIn = await ApiService.restoreSession();
  Map<String, dynamic>? userData = await SessionManager.getUserData();
  if (startLoggedIn && (userData == null || userData['user_type'] == null)) {
    try {
      await ApiService.getAndCacheCurrentUser();
      userData = await SessionManager.getUserData();
    } catch (_) {}
  }
  final alreadyRespondedToday =
      userData != null && userData['already_responded_today'] == true;
  final userType = (userData?['user_type'] as String?) ?? 'unknown';
  // A profile left in storage without a session stands for nobody.
  SessionManager.profile.value = startLoggedIn ? userData : null;
  SessionManager.kind.value =
      (startLoggedIn ? SessionManager.kindOf(userData) : null) ??
          SessionKind.none;
  final appState = await AppState.load();
  setHtmlLang(appState.language);
  runApp(
    MyApp(
      startLoggedIn: startLoggedIn,
      startInActivities: alreadyRespondedToday,
      userType: userType,
      appState: appState,
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool startLoggedIn;
  final bool startInActivities;
  final String userType;
  final AppState appState;
  const MyApp({
    super.key,
    this.startLoggedIn = false,
    this.startInActivities = false,
    this.userType = 'unknown',
    required this.appState,
  });

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: appState,
      child: ListenableBuilder(
        listenable: appState,
        builder: (context, _) => MaterialApp(
            title: 'LMLG - BitsxLaMarató 2025',
            navigatorKey: NavigationService.navigatorKey,
            debugShowCheckedModeBanner: false,
            theme: nsTheme(Brightness.light),
            darkTheme: nsTheme(Brightness.dark),
            themeMode: appState.themeMode,
            builder: (context, child) {
              setHtmlCalm(calm(context));
              return child!;
            },
            home: startLoggedIn
                ? (userType == 'doctor'
                    ? DoctorHomePage(initialDarkMode: appState.isDark)
                    : (startInActivities
                        ? PatientMenuPage(initialDarkMode: appState.isDark)
                        : const MicScreen()))
                : LandingPage(initialDarkMode: appState.isDark),
            routes: {
              '/landing': (context) =>
                  LandingPage(initialDarkMode: appState.isDark),
              '/initial': (context) =>
                  InitialPage(initialDarkMode: appState.isDark),
              '/register': (context) => const RegisterLobby(),
              '/login': (context) => const LoginScreen(),
              '/doctor': (context) =>
                  DoctorHomePage(initialDarkMode: appState.isDark),
            }),
      ),
    );
  }
}
