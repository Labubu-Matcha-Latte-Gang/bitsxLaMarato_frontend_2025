import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../demo/clock.dart' as app_clock;
import '../../../domain/patient_summary.dart';
import '../../../domain/review_rules.dart';
import '../../../qa/qa.dart';
import '../../../models/user_models.dart';
import '../../../routing/patient_key.dart';
import '../../../services/api_service.dart';
import '../../../services/patient_repository.dart';
import '../../../services/session_manager.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/announce.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/chips.dart';
import '../../../widgets/shell/doctor_shell.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';
import '../../../widgets/steady_scroll.dart';
import '../../../widgets/toast.dart';
import 'dialogs/compare_dialog.dart';
import 'widgets/patient_row.dart';
import 'widgets/patient_search.dart';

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
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = SteadyScrollController();

  /// Holds the focus of everything in the scrolling part.
  final _listFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// The compare bar, which lies over the list, and its height once laid out.
  final _barKey = GlobalKey();
  double _barHeight = 66;
  bool _barShown = false;

  /// A key was used more lately than a pointer: only then is the list moved
  /// for the focus. A click leaves it where it is.
  bool _keyboard = false;

  /// Emails with an add or unlink on its way.
  final _busy = <String>{};
  Timer? _debounce;

  /// Counts the searches; an answer to an older one is dropped.
  int _searches = 0;

  /// The answer for the text in the field, null until it has come.
  List<UserProfile>? _found;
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
    FocusManager.instance.addListener(_reveal);
    HardwareKeyboard.instance.addHandler(_key);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  bool _key(KeyEvent event) {
    _keyboard = true;
    return false;
  }

  void _pointer(PointerEvent event) {
    if (event is PointerDownEvent) _keyboard = false;
  }

  /// The list runs on under the compare bar: a control that takes the focus
  /// there is scrolled out from behind it.
  void _reveal() {
    final focused = FocusManager.instance.primaryFocus;
    final bar = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (!_keyboard ||
        bar == null ||
        !_listFocus.hasFocus ||
        !_scroll.hasClients) {
      return;
    }
    final box = focused?.context?.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final bottom = box.localToGlobal(box.size.bottomLeft(Offset.zero)).dy;
    // Room for the focus ring.
    final hidden = bottom + 8 - bar.localToGlobal(Offset.zero).dy;
    if (hidden > 0) {
      _scroll.jumpTo(math.min(
          _scroll.offset + hidden, _scroll.position.maxScrollExtent));
    }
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
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    FocusManager.instance.removeListener(_reveal);
    HardwareKeyboard.instance.removeHandler(_key);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    _scroll.dispose();
    _listFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (_session != _repository.session) {
      // Nothing of the session that ended stays on the screen.
      _session = _repository.session;
      _selected.clear();
      _toReview = false;
      _busy.clear();
      _search.clear();
      _dropSearch();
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

  /// From two letters the own list is filtered and others are looked up.
  String get _query {
    final text = _search.text.trim();
    return text.length < 2 ? '' : text;
  }

  void _dropSearch() {
    _debounce?.cancel();
    _searches++;
    _found = null;
  }

  void _searchChanged(String _) {
    _dropSearch();
    final query = _query;
    if (query.isNotEmpty) {
      final search = _searches;
      _debounce = Timer(
          const Duration(milliseconds: 300), () => _ask(query, search));
    }
    setState(() {});
  }

  Future<void> _ask(String query, int search) async {
    try {
      final answer = await ApiService.searchPatientsForDoctor(query, limit: 12);
      if (!mounted || search != _searches) return;
      setState(() => _found = answer.results);
    } on ApiException catch (error) {
      if (!mounted || search != _searches) return;
      // Without a server the message is the raw exception, with the address
      // and the typed name in it.
      showNsToast(
          error.statusCode == 0
              ? 'No s’han pogut cercar els pacients.'
              : error.message,
          overlay: Overlay.maybeOf(context));
    }
  }

  /// Adds or unlinks. Says nothing once the page or its session is gone.
  Future<void> _change(
    String email, {
    required Future<bool> Function(String email) send,
    required String Function() done,
    required String failed,
    VoidCallback? then,
  }) async {
    setState(() => _busy.add(email));
    String message;
    try {
      if (!await send(email) || !mounted) return;
      message = done();
      then?.call();
    } catch (_) {
      if (!mounted) return;
      message = failed;
    }
    setState(() => _busy.remove(email));
    showNsToast(message, overlay: Overlay.maybeOf(context));
  }

  void _add(UserProfile patient) => _change(
        patient.email,
        send: _repository.add,
        // Added, but the list on screen may be the old one: say so.
        done: () => _repository.failed
            ? 'No s’han pogut carregar els pacients'
            : 'Pacient afegit a la teva llista.',
        failed: 'No s’ha pogut afegir el pacient.',
        then: () {
          _search.clear();
          _dropSearch();
        },
      );

  void _unlink(PatientEntry entry) => _change(
        entry.email,
        send: _repository.unlink,
        done: () => 'Pacient eliminat de la teva llista.',
        failed: 'No s’ha pogut desvincular el pacient.',
        then: () => _selected.remove(entry.email),
      );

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
    final padding = DoctorShell.contentPadding(size);
    // In the order of the list, and only those it still holds.
    final selected = [
      if (_preview == null)
        for (final entry in _repository.patients ?? const <PatientEntry>[])
          if (_selected.contains(entry.email)) entry,
    ];
    final appears = selected.isNotEmpty && !_barShown;
    _barShown = selected.isNotEmpty;
    if (selected.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final height = _barKey.currentContext?.size?.height;
        if (!mounted || height == null) return;
        // It grows with the reader's text size.
        if (height != _barHeight) setState(() => _barHeight = height);
        // It may have come down over the control that has the focus.
        if (appears) _reveal();
      });
    }
    return DoctorShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Only as high as its content, so that the bar follows a short list
          // and stays at the bottom of a long one, over the list.
          Flexible(
            child: Stack(
              children: [
                Focus(
                  focusNode: _listFocus,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: selected.isEmpty
                        ? padding
                        // The bar and its room: the last row scrolls clear.
                        : padding.copyWith(
                            bottom: 20 + _barHeight + 16 + padding.bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(context),
                        SizedBox(height: gap),
                        ..._body(context),
                      ],
                    ),
                  ),
                ),
                if (selected.isNotEmpty)
                  Positioned(
                    left: padding.left,
                    right: padding.right,
                    // 16 px above the page's own padding, as a sticky bar
                    // stands.
                    bottom: 16 + padding.bottom,
                    child: KeyedSubtree(
                        key: _barKey, child: _compareBar(context, selected)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compareBar(BuildContext context, List<PatientEntry> selected) {
    final c = NsColors.of(context);
    final count = selected.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 8, 8, 8),
      decoration: BoxDecoration(
        color: c.accentSoft,
        border: Border.all(color: c.outline),
        borderRadius: BorderRadius.circular(NsRadius.full),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                count == 1
                    ? '1 pacient seleccionat'
                    : '$count pacients seleccionats',
                style: nsText(16, 600, height: 1.5).copyWith(color: c.ink),
              ),
            ),
          ),
          const SizedBox(width: 12),
          NsButton(
            'Compara',
            onPressed: count < 2
                ? null
                : () => showCompareDialog(context,
                    repository: _repository,
                    patients: selected,
                    now: widget.now()),
          ),
        ],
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
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Focus(
            skipTraversal: true,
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
    final search = PatientSearchBox(
      controller: _search,
      focusNode: _searchFocus,
      onChanged: _searchChanged,
    );
    if (size.width >= NsWidth.twoColumns) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: title),
          const SizedBox(width: 48),
          SizedBox(width: 440, child: search),
        ],
      );
    }
    final gap = size.width >= NsWidth.tablet
        ? 18.0
        : size.height <= NsHeight.shortNarrowMax
            ? 8.0
            : 12.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [title, SizedBox(height: gap), search],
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
    if (entries.isEmpty && _query.isEmpty) {
      return [
        StateBox(
          muted: true,
          title: 'Encara no tens pacients assignats',
          text: 'Cerca’n un pel nom i afegeix-lo a la llista.',
          actions: [
            NsButton('Cerca pacients', onPressed: _searchFocus.requestFocus),
          ],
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
    // A search looks through the whole list, whatever the chip says.
    final query = _query;
    final searching = query.isNotEmpty;
    final shown = orderPatientsForDoctor(
      entries
          .where((e) => searching
              ? matchesPatient(e.profile, query)
              : !_toReview || summaryOf(e).needsReview)
          .toList(),
      summaryOf,
    );
    final listed = {for (final e in entries) e.email};
    final others = [
      if (searching)
        for (final patient in _found ?? const <UserProfile>[])
          if (!listed.contains(patient.email)) patient,
    ];
    // Only an answer can say that nobody is called like that.
    final nobody =
        searching && shown.isEmpty && others.isEmpty && _found != null;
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
      // Keyed: it keeps its wait while the rows around it come and go.
      SpokenResults(
        key: const ValueKey('search-results'),
        query: query,
        count: _found == null ? null : shown.length + others.length,
      ),
      if (searching && shown.isEmpty && !nobody)
        Text('Cap dels teus pacients coincideix amb la cerca.', style: muted),
      if (!searching) Padding(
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
                    onUnlink: _busy.contains(entry.email)
                        ? null
                        : () => _unlink(entry),
                    onRetry: () => _repository.retry(entry.email),
                  ),
                ),
            ],
          ),
        )
      else if (!searching)
        const StateBox(
          muted: true,
          title: 'Cap pacient per revisar',
          text: 'Ningú té una baixada clara ni fa dies que no participa.',
        ),
      if (others.isNotEmpty)
        OtherPatients(patients: others, busy: _busy, onAdd: _add),
      if (nobody)
        const StateBox(
          muted: true,
          title: 'Cap pacient coincideix amb la cerca',
          text: 'Revisa com està escrit el nom o prova amb el cognom.',
        ),
      if (!searching) Padding(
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
