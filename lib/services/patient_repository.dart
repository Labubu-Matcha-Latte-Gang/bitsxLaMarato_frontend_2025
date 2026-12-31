// The doctor's patients with their activity, in memory only and for one session.
import 'package:flutter/foundation.dart';

import '../domain/patient_summary.dart';
import '../models/patient_activity.dart';
import '../models/user_models.dart';
import 'api_service.dart';
import 'session_manager.dart';

/// One patient of the list. [activity] comes with the list; an older backend
/// sends none, and then [data] is the patient's own record. [failed] means that
/// record could not be loaded.
class PatientEntry {
  const PatientEntry(this.profile,
      {this.activity, this.data, this.failed = false});

  final UserProfile profile;
  final PatientActivity? activity;
  final PatientDataResponse? data;
  final bool failed;

  String get email => profile.email;

  PatientSummary summary({DateTime? now}) => data != null
      ? summarizePatientData(data!, now: now)
      : summarizePatientActivity(activity, now: now);
}

/// Nothing is written to disk. Every change of [SessionManager.kind], and a
/// sign-in as another account, empties the list; work that is still running
/// then sends no further request and stores nothing. Requests go one after the
/// other: the backend has one synchronous worker.
class PatientRepository extends ChangeNotifier {
  PatientRepository() {
    SessionManager.kind.addListener(_clear);
    SessionManager.profile.addListener(_checkAccount);
  }

  static final PatientRepository instance = PatientRepository();

  List<PatientEntry>? _patients;
  String? _account;
  bool _failed = false;
  Future<void>? _loading;
  Future<void>? _tail;
  int _session = 0;

  /// Null until a load has succeeded.
  List<PatientEntry>? get patients => _patients;
  bool get loading => _loading != null;

  /// The last load of the list failed; [patients] keeps what it had.
  bool get failed => _failed;

  /// Changes whenever the list is emptied.
  int get session => _session;

  PatientEntry? byEmail(String email) {
    for (final entry in _patients ?? const <PatientEntry>[]) {
      if (entry.email == email) return entry;
    }
    return null;
  }

  static String? get _currentAccount =>
      SessionManager.profile.value?['email']?.toString();

  void _checkAccount() {
    final next = _currentAccount;
    if (_account != null && next != null && next != _account) _clear();
  }

  void _clear() {
    _session++;
    _patients = null;
    _account = null;
    _failed = false;
    _loading = null;
    _tail = null;
    notifyListeners();
  }

  /// Runs [work] after the work already queued, unless the session has ended by
  /// then. [work] must not throw.
  Future<void> _queue(Future<void> Function(int session) work) {
    final session = _session;
    Future<void> run() async {
      if (session == _session) await work(session);
    }

    final previous = _tail;
    final next = previous == null ? run() : previous.then((_) => run());
    _tail = next;
    return next.whenComplete(() {
      if (identical(_tail, next)) _tail = null;
    });
  }

  /// Fetches the list anew. A call during a load joins it.
  Future<void> load() {
    final running = _loading;
    if (running != null) return running;
    _account ??= _currentAccount;
    final done = _queue(_fetchList);
    _loading = done;
    return done.whenComplete(() {
      if (identical(_loading, done)) {
        _loading = null;
        notifyListeners();
      }
    });
  }

  /// [reuse] keeps the records already fetched, after a patient was added.
  Future<void> _fetchList(int session, {bool reuse = false}) async {
    _failed = false;
    try {
      final list = await ApiService.getDoctorPatientsWithActivity();
      if (session != _session) return;
      final entries = <PatientEntry>[];
      for (final patient in list) {
        var entry = PatientEntry(patient.profile, activity: patient.activity);
        if (patient.activity == null) {
          final known = reuse ? byEmail(patient.profile.email) : null;
          entry = known?.data != null ? known! : await _fetchOne(entry);
          if (session != _session) return;
        }
        entries.add(entry);
      }
      _patients = entries;
    } catch (_) {
      if (session != _session) return;
      _failed = true;
    }
    notifyListeners();
  }

  Future<PatientEntry> _fetchOne(PatientEntry entry) async {
    try {
      final data =
          await ApiService.getPatientData(entry.email, graphs: false);
      return PatientEntry(entry.profile, data: data);
    } catch (_) {
      return PatientEntry(entry.profile, failed: true);
    }
  }

  /// Tries again the record of a patient shown without data.
  Future<void> retry(String email) => _queue((session) async {
        final old = byEmail(email);
        if (old == null || !old.failed) return;
        final entry = await _fetchOne(old);
        if (session != _session) return;
        _patients = [
          for (final other in _patients!) other.email == email ? entry : other,
        ];
        notifyListeners();
      });

  /// Both return false when the session ended meanwhile: then nothing changed
  /// here and the caller has nothing to say. A refusal throws.
  Future<bool> add(String email) => _change(
        () => ApiService.assignPatientsToDoctor([email]),
        (session) => _queue((session) => _fetchList(session, reuse: true)),
      );

  Future<bool> unlink(String email) => _change(
        () => ApiService.unassignPatientsFromDoctor([email]),
        // Queued, so that a load begun before does not bring the patient back.
        (session) => _queue((_) async {
          _patients = _patients?.where((e) => e.email != email).toList();
          notifyListeners();
        }),
      );

  Future<bool> _change(Future<Object?> Function() send,
      Future<void> Function(int session) apply) async {
    final session = _session;
    try {
      await send();
    } catch (_) {
      if (session != _session) return false;
      rethrow;
    }
    if (session != _session) return false;
    await apply(session);
    return session == _session;
  }

  @override
  void dispose() {
    SessionManager.kind.removeListener(_clear);
    SessionManager.profile.removeListener(_checkAccount);
    super.dispose();
  }
}
