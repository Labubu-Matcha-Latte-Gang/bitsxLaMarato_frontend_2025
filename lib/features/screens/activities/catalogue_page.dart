import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/activity_registry.dart';
import '../../../models/activity_models.dart';
import '../../../qa/qa.dart';
import '../../../routing/page_transition.dart';
import '../../../services/api_service.dart';
import '../../../services/session_manager.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/announce.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/card_fan.dart';
import '../../../widgets/chips.dart';
import '../../../widgets/game_pictures.dart';
import '../../../widgets/icons.dart';
import '../../../widgets/ns_dialog.dart';
import '../../../widgets/segmented.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';
import '../../../widgets/steady_scroll.dart';
import 'activity_row.dart';

typedef _Family = ({
  String key,
  String name,
  String description,
  String kind,
});

const _families = <_Family>[
  (key: 'memory', name: 'Memory', description: 'Troba les parelles girant les cartes.', kind: 'Memòria'),
  (key: 'wordle', name: 'Wordle', description: 'Endevina la paraula de 5 lletres en 6 intents.', kind: 'Paraules'),
  (key: 'sorting', name: 'Sorting', description: 'Ordena les cartes seguint patrons lògics.', kind: 'Lògica'),
  (key: 'sudoku', name: 'Sudoku', description: 'Resol el trencaclosques numèric 9x9.', kind: 'Lògica'),
];

const _unavailableTitles = [
  'Memoritzar seqüències',
  'Suma ràpida',
  'Fluïdesa alternant',
  'Troba l’intrús',
  'Planifica la ruta',
];

class CataloguePage extends StatefulWidget {
  const CataloguePage({super.key, this.tests = false, this.loadActivities});

  final bool tests;
  final Future<List<Activity>> Function()? loadActivities;

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  final _query = TextEditingController();
  final _scroll = SteadyScrollController();
  List<CatalogueItem> _items = [];
  String? _category;
  bool _loading = true;
  bool _failed = false;
  bool _opened = false;
  bool get _demo => SessionManager.isDemo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    final preview = kQa && _demo ? qaState(ModalRoute.of(context)?.settings) : null;
    switch (preview) {
      case 'loading':
        return;
      case 'error':
        _loading = false;
        _failed = true;
      default:
        if (preview == 'empty') _query.text = 'escacs';
        _load();
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final loader = widget.loadActivities;
      final results = await (loader == null ? ApiService.listActivities() : loader());
      if (!mounted) return;
      setState(() {
        _items = results
            .map(CatalogueItem.fromActivity)
            .where((item) => item.isTest == widget.tests && !item.unavailable)
            .toList();
        if (widget.tests) {
          _items.addAll(_unavailableTitles.map((name) =>
              CatalogueItem.fromEntry(lookupActivity(name)!)));
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _switchTab(bool tests) {
    if (widget.tests == tests) return;
    Navigator.of(context).pushReplacementNamed(tests ? '/tests' : '/activities');
  }

  void _clear() {
    setState(() {
      _query.clear();
      _category = null;
    });
  }

  Future<void> _open(BuildContext context, CatalogueItem item) async {
    if (item.unavailable) {
      await _showUnavailable(context, item);
      return;
    }
    final route = item.route;
    if (route != null) {
      Navigator.of(context).pushNamed(route, arguments: item.id);
      return;
    }
    await showNsDialog<void>(
      context,
      width: 440,
      builder: (dialog) => NsDialog(
        title: item.title,
        children: const [Text('Aquesta activitat no està disponible en aquesta versió.')],
        actions: [NsButton('Tanca', onPressed: () => Navigator.pop(dialog))],
      ),
    );
  }

  Future<void> _showUnavailable(BuildContext context, CatalogueItem item) async {
    final closeKey = GlobalKey();
    // The design gives its picture 64% of the dialog, 240 px at most.
    final pictureWidth = math.min(
        240.0, .64 * (math.min(440.0, MediaQuery.sizeOf(context).width) - 40));
    // As a browser does with the focused button of a tall dialog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final close = closeKey.currentContext;
      if (close != null) Scrollable.ensureVisible(close, alignment: .5);
    });
    final goToStroop = await showNsDialog<bool>(
      context,
      width: 440,
      builder: (dialog) => NsDialog(
        title: item.title,
        heading: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _ScaledTestPicture(item.pictureKey, width: pictureWidth)),
            const SizedBox(height: 18),
            Semantics(header: true, child: Text(item.title, style: nsText(26, 650, height: 1.2, tracking: -.018))),
          ],
        ),
        children: [
          Text(item.description),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 7,
              children: [
                Text('Tipus',
                    style: nsText(18, 400, height: 1.5)
                        .copyWith(color: NsColors.of(context).ink2)),
                Text(item.category, style: nsText(18, 600, height: 1.5)),
              ],
            ),
          ),
          Text(
            _demo
                ? 'Aquest test no està disponible a la demo. L’únic que hi pots fer és el Stroop Test.'
                : 'Aquest test encara no està disponible. L’únic que pots fer ara és el Stroop Test.',
            style: nsText(15, 600, height: 1.35),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NsButton('Tanca', key: closeKey, kind: NsButtonKind.fill, big: true, autofocus: true,
                  onPressed: () => Navigator.pop(dialog, false)),
              const SizedBox(height: 10),
              NsButton('Obre el Stroop Test', kind: NsButtonKind.line, big: true,
                  onPressed: () => Navigator.pop(dialog, true)),
            ],
          ),
        ],
      ),
    );
    if (goToStroop == true && context.mounted) {
      Navigator.of(context).pushNamed(lookupActivity('Stroop Test')!.route!);
    }
  }

  Future<void> _showFamily(BuildContext context, _Family family, List<CatalogueItem> items) async {
    final selected = await showNsDialog<CatalogueItem>(
      context,
      width: 600,
      builder: (dialog) => NsDialog(
        title: family.name,
        children: [
          Column(
            children: [
              for (final (index, item) in items.indexed)
                ActivityRow(
                  item: item,
                  demo: _demo,
                  inDialog: true,
                  last: index == items.length - 1,
                  onPressed: () => Navigator.pop(dialog, item),
                ),
            ],
          ),
        ],
        actions: [
          NsButton('Tanca', big: true, kind: NsButtonKind.line,
              onPressed: () => Navigator.pop(dialog)),
        ],
      ),
    );
    if (selected != null && context.mounted) await _open(context, selected);
  }

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 840;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final compactPhone = size.width < 600 && size.height <= 770;
    final headerWide = size.width >= 760;
    final top = wide ? shortDesktop ? 12.0 : 20.0 : 12.0;
    final bottom = wide ? shortDesktop ? 14.0 : 24.0 : 16.0;
    final horizontal = wide ? 48.0 : 20.0;
    final titleSize = pageTitleSize(size);
    final headlineHeight = compactPhone ? 44.0 : 48.0;
    final beforeHeader = headerWide ? shortDesktop ? 8.0 : 16.0 : compactPhone ? 4.0 : 10.0;
    final afterHeader = headerWide ? shortDesktop ? 14.0 : 24.0 : compactPhone ? 10.0 : 16.0;
    final headerGap = headerWide ? 24.0 : compactPhone ? 8.0 : 12.0;
    final tabs = NsSegmented<bool>(
      label: 'Catàleg',
      options: const {false: 'Activitats', true: 'Tests'},
      value: widget.tests,
      onChanged: _switchTab,
    );
    final search = _SearchBox(
      controller: _query,
      hint: widget.tests ? 'Cerca tests' : 'Cerca activitats',
      onChanged: (_) => setState(() {}),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final headerHeight = headerWide ? 52.0 : 102 + headerGap;
        final bodyHeight = math.max(0.0, constraints.maxHeight -
            top - headlineHeight - beforeHeader - headerHeight - afterHeader - bottom);
        return SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 52),
                    child: Semantics(
                      header: true,
                      child: Focus(
                        skipTraversal: true,
                        child: Text(widget.tests ? 'Tests' : 'Activitats',
                            style: nsText(titleSize, 650,
                                    height: headlineHeight / titleSize, tracking: -.026)
                                .copyWith(color: colors.ink,
                                    leadingDistribution: TextLeadingDistribution.even)),
                      ),
                    ),
                  ),
                  SizedBox(height: beforeHeader),
                  if (headerWide)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Row(children: [
                          SizedBox(width: 320, child: tabs),
                          SizedBox(width: headerGap),
                          Expanded(child: search),
                        ]),
                      ),
                    )
                  else ...[tabs, SizedBox(height: headerGap), search],
                  SizedBox(height: afterHeader),
                  _body(context, bodyHeight),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, double room) {
    final colors = NsColors.of(context);
    if (_loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Semantics(
              liveRegion: true,
              child: Text('S’estan carregant les activitats…',
                  style: nsText(18, 400, height: 1.5).copyWith(color: colors.ink2)),
            ),
          ),
          const NsSkeleton(),
        ],
      );
    }
    if (_failed) {
      return StateBox(
        error: true,
        title: 'No s’han pogut carregar les activitats',
        text: 'Comprova la connexió i torna-ho a provar.',
        actions: [NsButton('Torna-ho a provar', kind: NsButtonKind.fill, onPressed: _load)],
      );
    }
    if (_items.isEmpty && _query.text.trim().isEmpty) {
      return const StateBox(title: 'Cap activitat coincideix amb la cerca');
    }
    final query = foldActivityTitle(_query.text);
    if (_query.text.trim().isNotEmpty) {
      final categories = _items.map((item) => item.category).where((category) => category.isNotEmpty).toSet();
      final matches = _items.where((item) =>
          (_category == null || item.category == _category) &&
          foldActivityTitle('${item.title} ${item.description}').contains(query)).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SpokenResults(
              key: const ValueKey('search-results'),
              query: _query.text.trim(),
              count: matches.length),
          if (categories.length > 2)
            Semantics(
              container: true,
              label: 'Tipus d’activitat',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  NsChip('Tots', pressed: _category == null,
                      onPressed: () => setState(() => _category = null)),
                  for (final category in categories)
                    NsChip(category, pressed: _category == category,
                        onPressed: () => setState(() => _category = category)),
                ],
              ),
            ),
          if (matches.isEmpty)
            StateBox(
              title: 'Cap activitat coincideix amb la cerca',
              text: 'Prova una altra paraula o mostra-les totes.',
              actions: [NsButton('Mostra-les totes', kind: NsButtonKind.line, onPressed: _clear)],
            )
          else
            ..._rows(context, matches),
        ],
      );
    }

    if (widget.tests) {
      return _TileLayout(
        count: _items.length,
        room: room,
        tests: true,
        builder: (index, height) {
          final item = _items[index];
          return _CatalogueTile(
            index: index,
            height: height,
            title: item.title,
            description: item.description,
            picture: item.pictureKey,
            tests: true,
            route: item.unavailable ? null : item.route,
            unavailable: item.unavailable
                ? _demo ? 'No disponible a la demo' : 'Encara no disponible'
                : null,
            art: item.pictureKey == 'stroop'
                ? const StroopPictureBlock()
                : _ScaledTestPicture(item.pictureKey, width: MediaQuery.sizeOf(context).width < 1200 ? 120 : 168),
            onPressed: () => _open(context, item),
          );
        },
      );
    }

    final byFamily = {
      for (final family in _families)
        family: _items.where((item) => item.pictureKey.startsWith('${family.key}_')).toList(),
    }..removeWhere((_, items) => items.isEmpty);
    final families = byFamily.keys.toList();
    final otherItems = _items.where((item) =>
        !families.any((family) => item.pictureKey.startsWith('${family.key}_'))).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TileLayout(
          count: families.length,
          room: room,
          tests: false,
          builder: (index, height) {
            final family = families[index];
            final entries = byFamily[family]!;
            final count = entries.length;
            final units = family.key == 'memory'
                ? count == 1 ? 'joc' : 'jocs'
                : count == 1 ? 'nivell' : 'nivells';
            return _CatalogueTile(
              index: index,
              height: height,
              title: family.name,
              description: family.description,
              picture: family.key == 'sorting' ? 'sorting_guided' : family.key,
              tests: false,
              familyDetail: '${family.kind}, $count $units',
              art: _FamilyArt(family.key),
              onPressed: () => _showFamily(context, family, entries),
            );
          },
        ),
        ..._rows(context, otherItems),
      ],
    );
  }

  Iterable<Widget> _rows(BuildContext context, List<CatalogueItem> items) =>
      items.map((item) => ActivityRow(item: item, demo: _demo, onPressed: () => _open(context, item)));
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.hint, required this.onChanged});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(NsRadius.full),
      borderSide: BorderSide(color: colors.outline),
    );
    return Semantics(
      label: 'Cerca',
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: nsText(16, 400, height: 1.5).copyWith(color: colors.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintMaxLines: 3,
          hintStyle: nsText(16, 400, height: 1.5).copyWith(color: colors.ink2),
          prefixIcon: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
            child: NsIconView(NsIcon.find, color: colors.ink2),
          ),
          prefixIconConstraints: const BoxConstraints(minHeight: 52),
          contentPadding: const EdgeInsets.fromLTRB(0, 12, 20, 12),
          filled: true,
          fillColor: colors.surface,
          border: outline,
          enabledBorder: outline,
          focusedBorder: outline.copyWith(borderSide: BorderSide(color: colors.accent, width: 2)),
        ),
      ),
    );
  }
}

class _TileLayout extends StatelessWidget {
  const _TileLayout({required this.count, required this.room, required this.tests, required this.builder});

  final int count;
  final double room;
  final bool tests;
  final Widget Function(int, double) builder;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1000;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final compactPhone = size.width < 600 && size.height <= 770;
    final columns = wide ? 2 : 1;
    final rows = (count / columns).ceil();
    final gap = shortDesktop ? 14.0 : wide ? 20.0 : 10.0;
    final minimum = compactPhone ? 66.0 : shortDesktop ? 0.0 : 84.0;
    final trackHeight =
        wide ? math.max(minimum, (room - (rows - 1) * gap) / rows) : minimum;
    final height = math.min(trackHeight, 290.0);
    return Column(
      children: [
        for (var row = 0; row < rows; row++) ...[
          if (row > 0) SizedBox(height: gap),
          if (!wide)
            builder(row, height)
          else
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: trackHeight),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: builder(row * 2, height)),
                  SizedBox(width: gap),
                  Expanded(child: row * 2 + 1 < count ? builder(row * 2 + 1, height) : const SizedBox.shrink()),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _CatalogueTile extends StatelessWidget {
  const _CatalogueTile({
    required this.index,
    required this.height,
    required this.title,
    required this.description,
    required this.picture,
    required this.tests,
    required this.art,
    required this.onPressed,
    this.familyDetail,
    this.unavailable,
    this.route,
  });

  final int index;
  final double height;
  final String title;
  final String description;
  final String picture;
  final bool tests;
  final Widget art;
  final VoidCallback onPressed;
  final String? familyDetail;
  final String? unavailable;

  /// The game this tile opens without a dialog in between; its name flies there.
  final String? route;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1000;
    final smallArt = wide && size.width < 1200;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final compactPhone = size.width < 600 && size.height <= 770;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final radius = wide ? NsRadius.l : NsRadius.familyTile;
    final subtitleSize = wide ? tests ? 17.0 : 18.0 : 16.0;
    final titleSize = wide && tests ? 23.0 : shortDesktop ? 24.0 : wide ? 28.0 : 21.0;
    final detailText = [
      if (tests || size.width >= 600) description,
      if (familyDetail != null) familyDetail!,
    ];
    final name = Text(title,
        style: nsText(titleSize, 650, height: 1.25).copyWith(color: colors.ink));
    final content = NsPressable(
      onPressed: onPressed,
      radius: radius,
      pressScale: .985,
      builder: (context, hovered) => Container(
        constraints: BoxConstraints(minHeight: height),
        padding: EdgeInsets.symmetric(
          horizontal: wide ? smallArt && tests ? 24 : shortDesktop && !tests ? 28 : 32 : 16,
          vertical: wide ? tests || shortDesktop ? 16 : 28 : compactPhone ? 6 : shortDesktop ? 14 : 12,
        ),
        decoration: BoxDecoration(
          color: hovered ? colors.accentSoft : colors.surface,
          borderRadius: BorderRadius.circular(radius),
        ),
        foregroundDecoration: isLight
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: colors.line),
              )
            : null,
        child: Row(
          children: [
            if (!wide) ...[GamePicture(picture), const SizedBox(width: 16)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (route == null)
                    name
                  else
                    SharedName(tag: gameTitleTag(route), child: name),
                  if (wide) SizedBox(height: tests ? 4 : 8),
                  for (final detail in detailText)
                    Text(detail, style: nsText(subtitleSize, 400, height: wide ? 1.35 : size.width < 600 ? 27 / 16 : 1.5).copyWith(color: colors.ink2)),
                  if (unavailable != null)
                    Padding(
                      // From 600 px the design's grid adds its row gap.
                      padding: EdgeInsets.only(top: !wide && size.width >= 600 ? 8 : 4),
                      child: Text(unavailable!, style: nsText(15, 600, height: 1.35).copyWith(color: colors.ink)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            if (wide)
              SizedBox(
                width: tests ? smallArt ? 120 : 180 : 210,
                child: ExcludeSemantics(
                  child: AnimatedScale(
                    duration: calm(context) ? Duration.zero : NsDuration.tileArtHover,
                    curve: NsCurve.out,
                    scale: hovered && !calm(context) ? 1.04 : 1,
                    child: Center(child: art),
                  ),
                ),
              )
            else
              NsIconView(NsIcon.chev, color: colors.ink2),
          ],
        ),
      ),
    );
    if (calm(context)) return content;
    final delay = Duration(milliseconds: tests ? 30 * index : [0, 50, 90, 120][index]);
    final duration = NsDuration.listItem + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Interval(delay.inMilliseconds / duration.inMilliseconds, 1, curve: NsCurve.out),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, 12 * (1 - value)), child: child),
      ),
      child: content,
    );
  }
}

class StroopPictureBlock extends StatelessWidget {
  const StroopPictureBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final small = width >= 1000 && width < 1200;
    final artWidth = small ? 120.0 : 168.0;
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(small ? NsRadius.smallPictureBlock : NsRadius.familyTile),
        color: NsColors.of(context).stage,
      ),
      child: _ScaledTestPicture('stroop', width: artWidth),
    );
  }
}

class _ScaledTestPicture extends StatelessWidget {
  const _ScaledTestPicture(this.keyName, {required this.width});

  final String keyName;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * .7,
        child: FittedBox(child: GamePicture(keyName, width: 120)),
      );
}

class _FamilyArt extends StatelessWidget {
  const _FamilyArt(this.kind);

  final String kind;

  @override
  Widget build(BuildContext context) => switch (kind) {
        'memory' => CardFan(
            cards: const ['leon', 'piramides', 'loro'],
            width: _shortDesktop(context) ? 70 : 84,
          ),
        'wordle' => const _WordleArt(),
        'sorting' => const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SymbolCard(color: 0, shape: 0, count: 1, width: 62, radius: 10),
              SizedBox(width: 8),
              SymbolCard(color: 1, shape: 1, count: 2, width: 62, radius: 10),
              SizedBox(width: 8),
              SymbolCard(color: 3, shape: 3, count: 1, width: 62, radius: 10),
            ],
          ),
        _ => const _SudokuArt(),
      };
}

bool _shortDesktop(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 900 && size.height <= 760;
}

class _WordleArt extends StatelessWidget {
  const _WordleArt();

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    const word = 'PORTA';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < word.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          CustomPaint(
            foregroundPainter: i == 2 ? _DashedTileBorder(colors.accent) : null,
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: switch (i) {
                  0 || 3 => colors.accent,
                  2 => colors.accentSoft,
                  _ => colors.surface2,
                },
                borderRadius: BorderRadius.circular(NsRadius.s),
              ),
              child: Text(word[i], textScaler: TextScaler.noScaling, style: nsText(18, 700).copyWith(
                color: switch (i) {
                  0 || 3 => colors.onAccent,
                  2 => colors.ink,
                  _ => colors.ink2,
                },
              )),
            ),
          ),
        ],
      ],
    );
  }
}

class _DashedTileBorder extends CustomPainter {
  const _DashedTileBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1.5), const Radius.circular(6.5)));
    final paint = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 3;
    for (final metric in path.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 8) {
        canvas.drawPath(metric.extractPath(start, start + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedTileBorder oldDelegate) => oldDelegate.color != color;
}

class _SudokuArt extends StatelessWidget {
  const _SudokuArt();

  static const _values = '690170000350040100802360704000000908940000005000590630260050087081006490073082010';

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final extent = _shortDesktop(context) ? 124.0 : 150.0;
    return SizedBox.square(
      dimension: extent,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.ink, width: 2),
          borderRadius: BorderRadius.circular(NsRadius.gameCard),
        ),
        child: Column(
          children: [
            for (var row = 0; row < 9; row++)
              Expanded(child: Row(children: [
                for (var col = 0; col < 9; col++)
                  Expanded(child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(border: Border(
                      right: col == 8 ? BorderSide.none : BorderSide(
                          color: col % 3 == 2 ? colors.ink : colors.line,
                          width: col % 3 == 2 ? 2 : 1),
                      bottom: row == 8 ? BorderSide.none : BorderSide(
                          color: row % 3 == 2 ? colors.ink : colors.line,
                          width: row % 3 == 2 ? 2 : 1),
                    )),
                    child: _values[row * 9 + col] == '0'
                        ? null
                        : Text(_values[row * 9 + col],
                            textScaler: TextScaler.noScaling,
                            style: nsText(10, 650).copyWith(color: colors.ink)),
                  )),
              ])),
          ],
        ),
      ),
    );
  }
}
