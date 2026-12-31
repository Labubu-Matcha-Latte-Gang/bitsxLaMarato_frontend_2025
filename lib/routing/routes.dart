// Hash route table, session guard, initial parent stack and heading focus.
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import '../features/screens/activities/all_activities_page.dart'
    as activities_page;
import '../features/screens/activities/all_test_page.dart' as tests_page;
import '../features/screens/activities/games/memory_page.dart';
import '../features/screens/activities/games/memory_sets.dart';
import '../features/screens/activities/games/sorting.dart';
import '../features/screens/activities/games/stroop.dart';
import '../features/screens/activities/games/sudoku_easy.dart';
import '../features/screens/activities/games/sudoku_hard.dart';
import '../features/screens/activities/games/sudoku_med.dart';
import '../features/screens/activities/games/wordle_easy.dart';
import '../features/screens/activities/games/wordle_hard.dart';
import '../features/screens/activities/games/wordle_med.dart';
import '../features/screens/activities/recommended_activities_page.dart';
import '../features/screens/auth/auth_page.dart';
import '../features/screens/doctor/doctor_home_page.dart';
import '../features/screens/doctor/doctor_patient_detail_page.dart';
import '../features/screens/landing/landing_page.dart';
import '../features/screens/patient/diary_page.dart';
import '../features/screens/patient/flashcards.dart';
import '../features/screens/patient/home_page.dart';
import '../features/screens/patient/qr_generate_page.dart';
import '../models/activity_models.dart';
import '../services/session_manager.dart';
import '../widgets/shell/patient_shell.dart';
import 'page_transition.dart';

const _aliases = {
  '/landing': '/',
  '/initial': '/',
  '/login': '/auth',
  '/register': '/auth/register',
};

const _landingPaths = {'/', '/boira', '/parla', '/com', '/equip'};
const _publicPaths = {..._landingPaths, '/auth', '/auth/register'};
const _patientPaths = {
  '/patient',
  '/diary',
  '/recommended',
  '/superat',
  '/activities',
  '/tests',
  '/activities/memory-animals',
  '/activities/memory-monuments',
  '/activities/sudoku',
  '/activities/wordle',
  '/activities/sorting',
  '/tests/stroop',
  '/qr',
};
const _doctorPaths = {'/doctor', '/doctor/patient'};
const _allPaths = {..._publicPaths, ..._patientPaths, ..._doctorPaths};

const _screenOrder = [
  '/',
  '/auth',
  '/patient',
  '/diary',
  '/recommended',
  '/superat',
  '/activities',
  '/tests',
  '/activities/memory-animals',
  '/activities/memory-monuments',
  '/activities/sudoku',
  '/activities/wordle',
  '/activities/sorting',
  '/tests/stroop',
  '/qr',
  '/doctor',
  '/doctor/patient',
];

const _titles = {
  '/': 'Inici',
  '/boira': 'Inici',
  '/parla': 'Inici',
  '/com': 'Inici',
  '/equip': 'Inici',
  '/auth': 'Inicia sessió',
  '/auth/register': 'Crea un compte',
  '/patient': 'Avui',
  '/diary': 'Diari personal',
  '/recommended': 'Activitat recomanada',
  '/superat': 'Supera’t',
  '/activities': 'Activitats',
  '/tests': 'Tests',
  '/activities/memory-animals': 'Memory Animals',
  '/activities/memory-monuments': 'Memory Monuments',
  '/activities/sudoku': 'Sudoku',
  '/activities/wordle': 'Wordle',
  '/activities/sorting': 'Sorting',
  '/tests/stroop': 'Test de Stroop',
  '/qr': 'Informe mèdic',
  '/doctor': 'Els meus pacients',
  '/doctor/patient': 'Detall del pacient',
};

/// The home route for [kind]; only place that picks it.
String homeRoute(SessionKind kind, {required bool respondedToday}) =>
    switch (kind) {
      SessionKind.doctor || SessionKind.demoDoctor => '/doctor',
      SessionKind.patient ||
      SessionKind.demoPatient =>
        respondedToday ? '/activities' : '/patient',
      SessionKind.none => '/',
    };

bool _isPatient(SessionKind kind) =>
    kind == SessionKind.patient || kind == SessionKind.demoPatient;

bool _isDoctor(SessionKind kind) =>
    kind == SessionKind.doctor || kind == SessionKind.demoDoctor;

/// Normalises [raw], resolves aliases and unknown addresses, and enforces the
/// session guard. On initial start at `/`, a signed-in session opens its home.
String resolveRoute(
  String? raw,
  SessionKind kind, {
  required bool respondedToday,
  bool initial = false,
}) {
  final uri = Uri.tryParse(raw ?? '/') ?? Uri(path: '/');
  var path = uri.path.isEmpty ? '/' : uri.path;
  if (!path.startsWith('/')) path = '/$path';
  if (path.length > 1 && path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  path = _aliases[path] ?? path;
  if (!_allPaths.contains(path)) {
    return homeRoute(kind, respondedToday: respondedToday);
  }
  if (initial && path == '/' && kind != SessionKind.none) {
    return homeRoute(kind, respondedToday: respondedToday);
  }
  if (_patientPaths.contains(path) && !_isPatient(kind)) return '/auth';
  if (_doctorPaths.contains(path) && !_isDoctor(kind)) return '/auth';
  return uri.hasQuery ? '$path?${uri.query}' : path;
}

/// The initial route stack so Back from a reloaded deep screen lands on its
/// parent instead of leaving the site.
List<String> initialRoutePaths(
  String initialRoute,
  SessionKind kind, {
  required bool respondedToday,
}) {
  final target = resolveRoute(
    initialRoute,
    kind,
    respondedToday: respondedToday,
    initial: true,
  );
  final path = Uri.parse(target).path;
  if (path == '/doctor/patient') return ['/doctor', target];
  if (path == '/tests/stroop') return ['/tests', target];
  if (path.startsWith('/activities/')) return ['/activities', target];
  return [target];
}

int routeOrder(String path) {
  final canonical = switch (path) {
    '/boira' || '/parla' || '/com' || '/equip' => '/',
    '/auth/register' => '/auth',
    _ => path,
  };
  final index = _screenOrder.indexOf(canonical);
  return index < 0 ? 0 : index;
}

int transitionDirection(String? fromPath, String toPath) =>
    fromPath != null && routeOrder(toPath) < routeOrder(fromPath) ? -1 : 1;

String routeTitle(String path) => '${_titles[path] ?? 'Inici'} | NeuroSight';

List<Route<dynamic>> buildInitialRoutes(
  String initialRoute,
  AppState state, {
  required bool calm,
}) {
  final respondedToday = state.profile?['already_responded_today'] == true;
  final paths = initialRoutePaths(
    initialRoute,
    state.kind,
    respondedToday: respondedToday,
  );
  return [
    for (final p in paths)
      _routeFor(
        RouteSettings(name: p),
        Uri.parse(p),
        state,
        direction: 1,
        calm: calm,
      ),
  ];
}

Route<dynamic> buildRoute(
  RouteSettings settings,
  AppState state, {
  String? fromPath,
  required bool calm,
}) {
  final respondedToday = state.profile?['already_responded_today'] == true;
  final target = resolveRoute(
    settings.name,
    state.kind,
    respondedToday: respondedToday,
  );
  final uri = Uri.parse(target);
  return _routeFor(
    RouteSettings(name: target, arguments: settings.arguments),
    uri,
    state,
    direction: transitionDirection(fromPath, uri.path),
    calm: calm,
  );
}

NsPageRoute<dynamic> _routeFor(
  RouteSettings settings,
  Uri uri,
  AppState state, {
  required int direction,
  required bool calm,
}) {
  return NsPageRoute<dynamic>(
    settings: settings,
    builder: (_) => _screenFor(uri, settings.arguments, state),
    direction: direction,
    calm: calm,
  );
}

Widget _screenFor(Uri uri, Object? arguments, AppState state) {
  final dark = state.isDark;
  final level = uri.queryParameters['level'];
  return switch (uri.path) {
    '/' ||
    '/boira' ||
    '/parla' ||
    '/com' ||
    '/equip' =>
      LandingPage(initialDarkMode: dark),
    '/auth' => const AuthPage(),
    '/auth/register' => const AuthPage(initialTab: AuthTab.register),
    '/patient' => PatientShell(
        currentRoute: uri.path,
        child: const PatientHomePage(),
      ),
    '/diary' => PatientShell(
        currentRoute: uri.path,
        child: const PatientDiaryPage(),
      ),
    '/recommended' => PatientShell(
        currentRoute: uri.path,
        child: RecommendedActivitiesPage(initialDarkMode: dark),
      ),
    '/superat' => PatientShell(
        currentRoute: uri.path,
        child: Flashcards(initialDarkMode: dark),
      ),
    '/activities' => PatientShell(
        currentRoute: uri.path,
        child: activities_page.AllActivitiesPage(initialDarkMode: dark),
      ),
    '/tests' => PatientShell(
        currentRoute: uri.path,
        child: tests_page.AllActivitiesPage(initialDarkMode: dark),
      ),
    // Keyed: without it one game's state would serve the other.
    '/activities/memory-animals' =>
      MemoryPage(key: const ValueKey('animals'), set: memoryAnimals),
    '/activities/memory-monuments' =>
      MemoryPage(key: const ValueKey('monuments'), set: memoryMonuments),
    '/activities/sudoku' => switch (level) {
        'med' => SudokuMedPage(isDarkMode: dark),
        'hard' => SudokuHardPage(isDarkMode: dark),
        _ => SudokuEasyPage(isDarkMode: dark),
      },
    '/activities/wordle' => switch (level) {
        'med' => WordleMedScreen(isDarkMode: dark),
        'hard' => WordleHardScreen(isDarkMode: dark),
        _ => WordleEasyScreen(isDarkMode: dark),
      },
    '/activities/sorting' => SortingActivityPage(
        activity: _sortingActivity(level),
        initialDarkMode: dark,
      ),
    '/tests/stroop' => SroopTestPage(isDarkMode: dark),
    '/qr' => PatientShell(
        currentRoute: uri.path,
        child: QRGeneratePage(initialDarkMode: dark),
      ),
    '/doctor' => DoctorHomePage(initialDarkMode: dark),
    '/doctor/patient' => DoctorPatientDetailPage(
        patientEmail: arguments is String ? arguments : '',
        initialDarkMode: dark,
      ),
    _ => LandingPage(initialDarkMode: dark),
  };
}

Activity _sortingActivity(String? level) => switch (level) {
      'std' => Activity(
          id: '963361f5-7ea8-45e4-ace7-b9d6bb567998',
          title: 'WCST: Pràctica Estàndard',
          description: '',
          activityType: 'sorting',
          difficulty: 3,
        ),
      'flex' => Activity(
          id: '1083340c-2a65-4a35-b292-c0f92829006d',
          title: 'WCST: Desafiament de Flexibilitat',
          description: '',
          activityType: 'sorting',
          difficulty: 4.8,
        ),
      _ => Activity(
          id: 'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0',
          title: 'WCST: Iniciació Guiada',
          description: '',
          activityType: 'sorting',
          difficulty: 1.5,
        ),
    };

/// Tracks the current route path and tab title across pushes, pops,
/// replacements and removals, and focuses the screen heading after each page
/// change (never on initial load or dialogs).
class NsRouteObserver extends NavigatorObserver {
  String? currentPath;
  final ValueNotifier<String> title = ValueNotifier(routeTitle('/'));
  final List<Route<dynamic>> _routes = [];
  bool _initialDone = false;
  bool _disposed = false;

  String? _pathOf(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null) return null;
    return Uri.tryParse(name)?.path;
  }

  String? _topNamedPath() {
    for (final route in _routes.reversed) {
      final path = _pathOf(route);
      if (path != null) return path;
    }
    return null;
  }

  void _syncPath() {
    currentPath = _topNamedPath();
    final next = routeTitle(currentPath ?? '/');
    if (title.value == next) return;
    // Initial routes are pushed during Navigator.initState; defer notifying so
    // the outer Title listener never rebuilds during build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_disposed) return;
        final latest = routeTitle(currentPath ?? '/');
        if (title.value != latest) title.value = latest;
      });
    } else {
      title.value = next;
    }
  }

  void dispose() {
    _disposed = true;
    title.dispose();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) {
      _routes.insert(0, route);
    } else {
      final index = _routes.indexOf(previousRoute);
      _routes.insert(index >= 0 ? index + 1 : _routes.length, route);
    }
    _syncPath();
    if (!_initialDone) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initialDone = true);
      return;
    }
    if (route is PageRoute) _scheduleHeadingFocus(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute != null) {
        _routes[index] = newRoute;
      } else {
        _routes.removeAt(index);
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    _syncPath();
    if (_initialDone && newRoute is PageRoute) _scheduleHeadingFocus(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _syncPath();
    if (_initialDone && route is PageRoute && previousRoute is PageRoute) {
      _scheduleHeadingFocus(previousRoute);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _syncPath();
  }

  void _scheduleHeadingFocus(PageRoute<dynamic> route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!route.isCurrent) return;
      final root = route.subtreeContext;
      if (root == null) return;
      final node = _findHeadingFocus(root);
      if (node != null && node.canRequestFocus) node.requestFocus();
    });
  }
}

FocusNode? _findHeadingFocus(BuildContext root) {
  FocusNode? result;
  void visit(Element element) {
    if (result != null) return;
    final widget = element.widget;
    if (widget is Semantics && widget.properties.header == true) {
      final ancestor = Focus.maybeOf(element, createDependency: false);
      result = (ancestor != null && ancestor is! FocusScopeNode)
          ? ancestor
          : _findChildFocus(element);
      return;
    }
    element.visitChildren(visit);
  }

  (root as Element).visitChildren(visit);
  return result;
}

FocusNode? _findChildFocus(Element root) {
  FocusNode? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget is Focus && element.widget is! FocusScope) {
      element.visitChildren((child) {
        final node = Focus.maybeOf(child, createDependency: false);
        if (node != null && node is! FocusScopeNode) found = node;
      });
      if (found != null) return;
    }
    element.visitChildren(visit);
  }

  root.visitChildren(visit);
  return found;
}
