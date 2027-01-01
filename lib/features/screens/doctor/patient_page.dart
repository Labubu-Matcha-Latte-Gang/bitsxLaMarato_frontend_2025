import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../demo/clock.dart' as app_clock;
import '../../../domain/patient_summary.dart';
import '../../../models/user_models.dart';
import '../../../platform/platform.dart' as platform;
import '../../../qa/qa.dart';
import '../../../routing/patient_key.dart';
import '../../../services/api_service.dart';
import '../../../services/patient_repository.dart';
import '../../../services/session_manager.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/ns_tabs.dart';
import '../../../widgets/shell/doctor_shell.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';
import '../../../widgets/toast.dart';
import 'dialogs/patient_qr_dialog.dart';
import 'dialogs/report_dialog.dart';
import 'dialogs/session_dialog.dart';
import 'panels/answers_panel.dart';
import 'panels/results_panel.dart';
import 'panels/scores_panel.dart';
import 'panels/speech_panel.dart';
import 'panels/speed_panel.dart';
import 'widgets/patient_header.dart';
import 'widgets/patient_summary_view.dart';

enum PatientTab {
  scores('Puntuacions'),
  speed('Velocitat'),
  speech('Parla'),
  answers('Respostes'),
  results('Resultats');

  const PatientTab(this.label);
  final String label;
}

/// One patient of the doctor's list (D355-356, D953-955, D972-976). The header
/// comes from the list at once, the record after it. Nothing of a session that
/// has ended stays on the screen.
class PatientPage extends StatefulWidget {
  const PatientPage({
    super.key,
    required this.id,
    this.repository,
    this.now = app_clock.now,
    this.download = ApiService.downloadPatientReport,
    this.save = platform.saveFile,
    this.generateQr,
  });

  /// The [patientKey] of the patient's email, from the address.
  final String id;
  final PatientRepository? repository;
  final DateTime Function() now;

  /// The report's PDF, how it is saved and how the QR code is asked for.
  final Future<Uint8List> Function(String email) download;
  final Future<void> Function(String name, Uint8List bytes, String mime) save;
  final PatientQr? generateQr;

  @override
  State<PatientPage> createState() => _PatientPageState();
}

class _PatientPageState extends State<PatientPage> {
  late final _repository = widget.repository ?? PatientRepository.instance;
  PatientTab _tab = PatientTab.scores;
  PatientEntry? _entry;
  PatientDataResponse? _data;
  bool _failed = false;
  bool _opened = false;

  /// The email the list opened this page with; the address alone has a key.
  String? _email;

  /// The repository's session that [_entry] and [_data] belong to.
  int _session = 0;

  /// A state a QA build was asked to show.
  String? _preview;

  /// A QA build asked for the QR dialog's colour choice.
  bool _qrColours = false;

  /// A report is on its way.
  bool _reporting = false;

  @override
  void initState() {
    super.initState();
    _session = _repository.session;
    _repository.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is String && patientKey(arguments) == widget.id) {
      _email = arguments;
    }
    if (kQa && SessionManager.isDemo) {
      _preview = qaState(ModalRoute.of(context)?.settings);
      if (_preview == 'colors') {
        _preview = null;
        _qrColours = true;
      }
    }
    if (_preview == null) _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_session == _repository.session) return;
    setState(() {
      _session = _repository.session;
      _entry = null;
      _data = null;
      _failed = true;
    });
  }

  /// Only the list says which patient a key stands for. Two can share one:
  /// then only the email tells, and without it neither is shown.
  PatientEntry? _find() {
    final email = _email;
    if (email != null) return _repository.byEmail(email);
    final matches = (_repository.patients ?? const <PatientEntry>[])
        .where((entry) => patientKey(entry.email) == widget.id);
    return matches.length == 1 ? matches.first : null;
  }

  Future<void> _load() async {
    _preview = null;
    final session = _session = _repository.session;
    bool current() => mounted && session == _repository.session;
    setState(() {
      _failed = false;
      _data = null;
      _entry = _find();
    });
    try {
      if (_entry == null) {
        await _repository.load();
        if (!current()) return;
        final found = _find();
        if (found == null) {
          setState(() => _failed = true);
          return;
        }
        setState(() => _entry = found);
      }
      final data =
          await ApiService.getPatientData(_entry!.email, graphs: false);
      if (current()) setState(() => _data = data);
    } catch (_) {
      // The exception's text holds the address with the email: never shown.
      if (current()) setState(() => _failed = true);
    }
  }

  void _back() {
    final navigator = Navigator.of(context);
    navigator.canPop()
        ? navigator.pop()
        : navigator.pushReplacementNamed('/doctor');
  }

  /// The demo shows its sample here; signed in, the PDF is saved. Nothing is
  /// saved or said once the session has ended or the user has left the page.
  Future<void> _report(PatientDataResponse data, PatientSummary summary,
      UserProfile profile) async {
    if (SessionManager.isDemo) {
      return showReportDialog(context,
          repository: _repository,
          profile: profile,
          scores: data.scores,
          summary: summary);
    }
    if (_reporting) return;
    _reporting = true;
    final session = _repository.session;
    final route = ModalRoute.of(context)!;
    final navigator = Navigator.of(context);
    bool wanted() =>
        mounted &&
        session == _repository.session &&
        route.isActive &&
        !coveredByPage(navigator, route);
    setState(() {});
    final name = '${profile.name} ${profile.surname}'
        .trim()
        // It becomes a file's name, on Android a path.
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '_');
    String? message;
    try {
      final bytes = await widget.download(profile.email);
      if (wanted()) {
        await widget.save('informe_$name.pdf', bytes, 'application/pdf');
        message = 'L’informe s’ha descarregat.';
      }
    } catch (_) {
      // The exception's text holds the address with the email: never shown.
      message = 'No s’ha pogut descarregar l’informe.';
    }
    _reporting = false;
    if (!mounted) return;
    setState(() {});
    if (message != null && wanted()) {
      showNsToast(message, overlay: Overlay.maybeOf(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = DoctorShell.contentPadding(size, detail: true);
    final side = padding.left;
    // The header starts further left than everything else.
    Widget inset(Widget child) => Padding(
        padding: const EdgeInsets.only(left: headerOutdent), child: child);
    // Text panels run on to the window's edge and keep the page's room below
    // their last line themselves (PanelScroll); the charts stop above it.
    final flush = _tab.index >= PatientTab.speech.index;
    Widget page(List<Widget> children, {Widget? panel}) => DoctorShell(
          detail: true,
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side - headerOutdent, padding.top,
                  side, panel == null ? padding.bottom : 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            // The panel fills what is left and scrolls in itself; in a window
            // too low for that the page scrolls as well.
            if (panel != null)
              SliverLayoutBuilder(builder: (context, sliver) {
                final rest = sliver.viewportMainAxisExtent -
                    sliver.precedingScrollExtent -
                    (flush ? 0 : padding.bottom);
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                      side, 0, side, flush ? 0 : padding.bottom),
                  sliver: SliverToBoxAdapter(
                    child:
                        SizedBox(height: math.max(200, rest), child: panel),
                  ),
                );
              }),
          ]),
        );

    final entry = _preview == null ? _entry : null;
    final failed = _preview == 'error' || (_preview == null && _failed);

    if (failed) {
      return page([
        inset(const PatientHeading('Detall del pacient', page: true)),
        inset(StateBox(
          error: true,
          title: 'No s’ha pogut carregar el pacient',
          text: 'Revisa la connexió o comprova que encara el tens assignat.',
          actions: [
            NsButton('Torna-ho a provar', onPressed: _load),
            NsButton('Els meus pacients',
                kind: NsButtonKind.line, onPressed: _back),
          ],
        )),
      ]);
    }

    final data = _preview == null ? _data : null;
    if (entry == null || data == null) {
      return page([
        if (entry == null)
          inset(const PatientHeading('Detall del pacient', page: true))
        else
          PatientHeader(profile: entry.profile, onBack: _back),
        const SizedBox(height: 12),
        inset(Semantics(
          liveRegion: true,
          child: Text('S’està carregant el pacient…',
              style: nsText(16, 400, height: 1.5)
                  .copyWith(color: NsColors.of(context).ink2)),
        )),
        const SizedBox(height: 24),
        inset(const NsSkeleton(heights: [120, 320])),
      ]);
    }

    final phone = size.width < NsWidth.tablet;
    // A short phone (L563) and a short wide window (L567) sit tighter.
    final shortPhone = phone && size.height <= NsHeight.shortNarrowMax;
    final shortWide = size.width >= NsWidth.twoColumns &&
        size.height <= NsHeight.shortWideMax;
    final headerGap = SizedBox(
        height: shortWide
            ? 4
            : shortPhone
                ? 6
                : 12);

    final now = widget.now();
    final summary = summarizePatientData(data, now: now);
    final profile = data.patient.email.isEmpty ? entry.profile : data.patient;
    if (!summary.hasAnyActivity) {
      return page([
        PatientHeader(profile: profile, onBack: _back),
        headerGap,
        inset(const StateBox(
          muted: true,
          title: 'Encara no hi ha dades',
          text:
              'Les puntuacions sortiran aquí quan respongui la primera pregunta o faci una activitat.',
        )),
      ]);
    }

    return page(
      [
        PatientHeader(
          profile: profile,
          onBack: _back,
          onQr: () => showPatientQrDialog(context,
              repository: _repository,
              email: profile.email,
              generate: widget.generateQr,
              colours: _qrColours),
          onReport: () => _report(data, summary, profile),
          reporting: _reporting,
        ),
        headerGap,
        inset(PatientSummaryView(summary: summary, now: now)),
        inset(NsTabs<PatientTab>(
          label: 'Dades del pacient',
          tabs: {for (final tab in PatientTab.values) tab: tab.label},
          value: _tab,
          onChanged: (tab) => setState(() => _tab = tab),
        )),
      ],
      panel: NsTabPanel(
        index: _tab.index,
        label: _tab.label,
        child: Padding(
          padding: EdgeInsets.only(
              top: shortWide
                  ? 10
                  : shortPhone
                      ? 8
                      : phone
                          ? 12
                          : 18),
          child: _panel(data, summary),
        ),
      ),
    );
  }

  Widget _panel(PatientDataResponse data, PatientSummary summary) =>
      switch (_tab) {
        PatientTab.scores => ScoresPanel(summary: summary),
        PatientTab.speed => SpeedPanel(scores: data.scores, summary: summary),
        PatientTab.speech => SpeechPanel(data: data),
        PatientTab.answers => AnswersPanel(data: data, now: widget.now()),
        PatientTab.results => ResultsPanel(data: data, summary: summary),
      };
}
