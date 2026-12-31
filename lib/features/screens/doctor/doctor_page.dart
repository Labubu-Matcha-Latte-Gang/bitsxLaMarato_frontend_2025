import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../demo/clock.dart' as app_clock;
import '../../../domain/patient_summary.dart';
import '../../../domain/review_rules.dart';
import '../../../qa/qa.dart';
import '../../../routing/patient_key.dart';
import '../../../services/patient_repository.dart';
import '../../../services/session_manager.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/chips.dart';
import '../../../widgets/shell/doctor_shell.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';
import '../../../widgets/toast.dart';
import 'widgets/patient_row.dart';

/// The doctor's patient list (D338-349, D396-408, D651, D932-939).
class DoctorPage extends StatefulWidget {
  const DoctorPage({super.key, this.repository, this.now = app_clock.now});

  final PatientRepository? repository;
  final DateTime Function() now;

  @override
  State<DoctorPage> createState() => _DoctorPageState();
}

class _DoctorPageState extends State<DoctorPage> {
  late final _repository = widget.repository ?? PatientRepository.instance;
  final _selected = <String>{};
  bool _toReview = false;
  bool _opened = false;
  int _session = 0;

  /// A state a QA build was asked to show.
  String? _preview;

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
    if (kQa && SessionManager.isDemo) {
      _preview = qaState(ModalRoute.of(context)?.settings);
    }
    if (_preview == null) _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_session != _repository.session) {
      // Nothing of the session that ended stays on the screen.
      _session = _repository.session;
      _selected.clear();
      _toReview = false;
    }
    setState(() {});
  }

  Future<void> _load() async {
    _preview = null;
    final done = _repository.load();
    final session = _repository.session;
    if (mounted) setState(() {});
    await done;
    // The list on screen is the old one: say that it could not be refreshed.
    if (mounted &&
        session == _repository.session &&
        _repository.failed &&
        _repository.patients != null) {
      showNsToast('No s’han pogut carregar els pacients',
          overlay: Overlay.maybeOf(context));
    }
  }

  void _open(PatientEntry entry) {
    Navigator.of(context).pushNamed(
      '/doctor/patient?p=${patientKey(entry.email)}',
      arguments: entry.email,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final gap = size.width >= NsWidth.tablet
        ? 20.0
        : size.height <= NsHeight.shortNarrowMax
            ? 8.0
            : 12.0;
    return DoctorShell(
      child: SingleChildScrollView(
        padding: DoctorShell.contentPadding(size),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            SizedBox(height: gap),
            ..._body(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final profile = SessionManager.profile.value;
    final doctor = [profile?['name'], profile?['surname']]
        .map((part) => part?.toString().trim() ?? '')
        .where((part) => part.isNotEmpty)
        .join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Focus(
            child: Text('Els meus pacients',
                style: nsText(doctorTitleSize(size), 650,
                        height: 1.2, tracking: -.026)
                    .copyWith(color: c.ink)),
          ),
        ),
        const SizedBox(height: 6),
        Text(doctor.isEmpty ? 'Espai del metge' : 'Espai del metge, $doctor',
            style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2)),
      ],
    );
  }

  Widget _loading(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Semantics(
              liveRegion: true,
              child: Text('S’estan carregant els pacients…',
                  style: nsText(16, 400, height: 1.5)
                      .copyWith(color: NsColors.of(context).ink2)),
            ),
          ),
          const NsSkeleton(),
        ],
      );

  Widget _failure() => StateBox(
        error: true,
        muted: true,
        title: 'No s’han pogut carregar els pacients',
        text: 'Comprova la connexió i torna-ho a provar.',
        actions: [NsButton('Torna-ho a provar', onPressed: _load)],
      );

  List<Widget> _body(BuildContext context) {
    if (_preview == 'loading') return [_loading(context)];
    final entries = _preview == 'empty'
        ? const <PatientEntry>[]
        : _preview == 'error'
            ? null
            : _repository.patients;
    if (entries == null) {
      return [
        if (_preview == 'error' || _repository.failed)
          _failure()
        else
          _loading(context),
      ];
    }
    if (entries.isEmpty) {
      return const [
        StateBox(
          muted: true,
          title: 'Encara no tens pacients assignats',
          text: 'Cerca’n un pel nom i afegeix-lo a la llista.',
        ),
      ];
    }
    return _list(context, entries);
  }

  List<Widget> _list(BuildContext context, List<PatientEntry> entries) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final now = widget.now();
    final summaries = {
      for (final entry in entries) entry.email: entry.summary(now: now),
    };
    PatientSummary summaryOf(PatientEntry e) => summaries[e.email]!;
    final flagged =
        entries.where((e) => summaryOf(e).needsReview).toList().length;
    final shown = orderPatientsForDoctor(
      entries.where((e) => !_toReview || summaryOf(e).needsReview).toList(),
      summaryOf,
    );
    final muted = nsText(16, 400, height: 1.5).copyWith(color: c.ink2);
    final small = nsText(15, 400, height: 1.5).copyWith(color: c.ink2);
    // 86 characters of the design, measured by its digit.
    final ch = (TextPainter(
      text: TextSpan(text: '0', style: small),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout())
        .width;

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 10,
          children: [
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'Filtra els pacients',
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                NsChip('Tots (${entries.length})',
                    pressed: !_toReview,
                    onPressed: () => setState(() => _toReview = false)),
                NsChip('Per revisar ($flagged)',
                    pressed: _toReview,
                    onPressed: () => setState(() => _toReview = true)),
              ]),
            ),
            Text('Selecciona dos pacients o més per comparar-los.',
                style: muted),
          ],
        ),
      ),
      if (shown.isNotEmpty)
        Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (size.width >= NsWidth.doctorTable) const PatientTableHeader(),
              for (final (index, entry) in shown.indexed)
                _Enter(
                  key: ValueKey(entry.email),
                  index: index,
                  child: PatientRow(
                    entry: entry,
                    summary: summaryOf(entry),
                    now: now,
                    selected: _selected.contains(entry.email),
                    onSelect: (on) => setState(() => on
                        ? _selected.add(entry.email)
                        : _selected.remove(entry.email)),
                    onOpen: () => _open(entry),
                    onUnlink: null,
                    onRetry: () => _repository.retry(entry.email),
                  ),
                ),
            ],
          ),
        )
      else
        const StateBox(
          muted: true,
          title: 'Cap pacient per revisar',
          text: 'Ningú té una baixada clara ni fa dies que no participa.',
        ),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(240, 86 * ch)),
            child: Text(
              '«Per revisar» vol dir que la puntuació global ha baixat '
              '$dropPoints punts o més en $dropWeeks setmanes, o que fa '
              '$idleDays dies o més que no hi ha activitat. Descriu un canvi '
              'en les dades, no un diagnòstic.',
              style: small,
            ),
          ),
        ),
      ),
    ];
  }
}

/// A row rises into place, a little later than the one above it.
class _Enter extends StatelessWidget {
  const _Enter({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (calm(context)) return child;
    final delay = Duration(milliseconds: 50 * math.min(index, 12));
    final duration = NsDuration.listItem + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Interval(delay.inMilliseconds / duration.inMilliseconds, 1,
          curve: NsCurve.out),
      builder: (context, value, child) => Opacity(
        opacity: value,
        alwaysIncludeSemantics: true,
        child: Transform.translate(
            offset: Offset(0, 12 * (1 - value)), child: child),
      ),
      child: child,
    );
  }
}
