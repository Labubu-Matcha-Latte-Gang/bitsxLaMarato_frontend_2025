import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../models/flashcard_models.dart';
import '../../../qa/qa.dart';
import '../../../services/api_service.dart';
import '../../../services/session_manager.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/icons.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';

class SuperatPage extends StatefulWidget {
  const SuperatPage({super.key, this.loadRecommendation});

  final Future<Flashcard> Function()? loadRecommendation;

  @override
  State<SuperatPage> createState() => _SuperatPageState();
}

class _SuperatPageState extends State<SuperatPage> {
  Flashcard? _card;
  bool _loading = true;
  bool _failed = false;
  bool _back = false;
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    final preview = kQa && SessionManager.isDemo
        ? qaState(ModalRoute.of(context)?.settings)
        : null;
    switch (preview) {
      case 'loading':
        return;
      case 'empty':
        _loading = false;
      case 'error':
        _loading = false;
        _failed = true;
      default:
        _back = preview == 'back';
        _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _loading = true;
    });
    try {
      final card = await (widget.loadRecommendation ?? ApiService.getRecommendedTask)();
      if (!mounted) return;
      setState(() {
        _card = card.recommendation.trim().isEmpty ? null : card;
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

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 840;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final tightDesktop = size.width >= 900 && size.height <= 640;
    final compactPhone = size.width < 600 && size.height <= 770;
    final tightPhone = size.width < 600 && size.height <= 710;
    final horizontal = wide ? 48.0 : 20.0;
    final top = wide ? (shortDesktop ? 12.0 : 20.0) : 12.0;
    final bottom = wide ? (shortDesktop ? 14.0 : 24.0) : 16.0;
    final titleSize = pageTitleSize(size);
    final muted = nsText(18, 400, height: 1.5).copyWith(color: colors.ink2);
    final card = _card;

    Widget wrap(Widget child) => Center(
          child: Container(
            constraints: BoxConstraints(maxWidth: 1120 + horizontal * 2),
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: child,
          ),
        );

    Widget? body;
    Widget? face;
    Widget? footer;
    if (_loading) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Semantics(
                liveRegion: true,
                child: Text('S’està preparant la recomanació…', style: muted)),
          ),
          const NsSkeleton(heights: [380]),
        ],
      );
    } else if (_failed) {
      body = StateBox(
        error: true,
        title: 'No s’ha pogut carregar la recomanació',
        text: 'Comprova la connexió i torna-ho a provar.',
        actions: [
          NsButton('Torna-ho a provar',
              kind: NsButtonKind.fill, onPressed: _load),
        ],
      );
    } else if (card == null) {
      body = StateBox(
        title: 'Cap recomanació disponible',
        text: 'Torna-hi després de respondre la pregunta d’avui o de fer una activitat.',
        actions: [
          NsButton('Pregunta d’avui',
              big: true,
              kind: NsButtonKind.fill,
              onPressed: () => Navigator.of(context).pushReplacementNamed('/patient')),
        ],
      );
    } else {
      face = Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: TweenAnimationBuilder<double>(
            duration: calm(context) ? Duration.zero : NsDuration.flipCard,
            curve: NsCurve.turn,
            tween: Tween(end: _back ? 1 : 0),
            builder: (context, amount, _) {
              final showBack = amount >= .5;
              final angle = math.pi * (showBack ? 1 - amount : -amount);
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 1600)
                  ..rotateY(angle),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(NsRadius.l),
                    border: Border.all(color: colors.line),
                    color: showBack ? colors.accentSoft : colors.surface,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Both faces are laid out, so the card has the height of
                      // the taller one. The hidden one takes no pointer, focus
                      // or screen reader.
                      for (final side in [false, true])
                        IgnorePointer(
                          ignoring: side != showBack,
                          child: ExcludeFocus(
                            excluding: side != showBack,
                            child: ExcludeSemantics(
                              excluding: side != showBack,
                              child: Opacity(
                                opacity: side == showBack ? 1 : 0,
                                child: _RecommendationFace(
                                  card: card,
                                  back: side,
                                  compactPhone: compactPhone,
                                  shortDesktop: shortDesktop,
                                  tightDesktop: tightDesktop,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      footer = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: tightDesktop ? 8 : compactPhone ? 10 : 16),
          Center(
            child: NsButton(
              _back ? 'Torna al repte' : 'Gira la targeta',
              big: true,
              kind: NsButtonKind.fill,
              icon: NsIcon.redo,
              minHeight: tightDesktop || tightPhone ? 50 : null,
              onPressed: () => setState(() => _back = !_back),
            ),
          ),
          SizedBox(height: shortDesktop || compactPhone ? 8 : 20),
          Text(
            SessionManager.isDemo
                ? 'Recomanació de mostra, escrita per a la demo.'
                : 'Recomanació orientativa. No substitueix el criteri del teu metge.',
            textAlign: TextAlign.center,
            style: nsText(tightPhone ? 14 : 16, 400, height: 1.5)
                .copyWith(color: colors.ink2),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: top),
            child: wrap(Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 52),
                  child: Semantics(
                    header: true,
                    child: Focus(
                      skipTraversal: true,
                      child: Text('Supera’t',
                          style: nsText(titleSize, 650,
                                  height: (compactPhone ? 44 : 48) / titleSize,
                                  tracking: -.026)
                              .copyWith(
                                  color: colors.ink,
                                  leadingDistribution:
                                      TextLeadingDistribution.even)),
                    ),
                  ),
                ),
                if (!compactPhone)
                  Text('Activitats per ajudar-te a superar els teus reptes.',
                      style: muted),
              ],
            )),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final remaining =
                constraints.viewportMainAxisExtent - constraints.precedingScrollExtent;
            return SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0.0, remaining)),
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottom),
                  child: face == null
                      // The design centres these states in the room left.
                      ? Align(
                          child: wrap(SizedBox(width: double.infinity, child: body)))
                      : wrap(_CardLayout(
                          minHeight: math.max(0.0, remaining - bottom),
                          face: face,
                          footer: footer!,
                        )),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Positions the card between the heading and a footer pinned to the content bottom.
/// Both children keep their natural height, so a short viewport can scroll.
class _CardLayout extends MultiChildRenderObjectWidget {
  _CardLayout({
    required this.minHeight,
    required Widget face,
    required Widget footer,
  }) : super(children: [face, footer]);

  final double minHeight;

  @override
  _RenderCardLayout createRenderObject(BuildContext context) => _RenderCardLayout(minHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderCardLayout renderObject) {
    renderObject.minHeight = minHeight;
  }
}

class _CardParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderCardLayout extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _CardParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CardParentData> {
  _RenderCardLayout(this._minHeight);

  double _minHeight;

  set minHeight(double value) {
    if (_minHeight == value) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardParentData) child.parentData = _CardParentData();
  }

  @override
  void performLayout() {
    final face = firstChild!;
    final footer = lastChild!;
    final childConstraints = BoxConstraints.tightFor(width: constraints.maxWidth);
    face.layout(childConstraints, parentUsesSize: true);
    footer.layout(childConstraints, parentUsesSize: true);
    final occupied = face.size.height + footer.size.height;
    size = constraints.constrain(Size(constraints.maxWidth, math.max(_minHeight, occupied)));
    (face.parentData! as _CardParentData).offset =
        Offset(0, (size.height - occupied) / 2);
    (footer.parentData! as _CardParentData).offset =
        Offset(0, size.height - footer.size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _RecommendationFace extends StatelessWidget {
  const _RecommendationFace({
    required this.card,
    required this.back,
    required this.compactPhone,
    required this.shortDesktop,
    required this.tightDesktop,
  });

  final Flashcard card;
  final bool back;
  final bool compactPhone;
  final bool shortDesktop;
  final bool tightDesktop;

  String _areaName(String name) => switch (name.toLowerCase()) {
        'memory' => 'Memòria',
        'attention' => 'Atenció',
        'concentration' => 'Concentració',
        'speed' => 'Velocitat',
        'alternating_fluency' => 'Fluïdesa alternant',
        'multitasking' => 'Multitasca',
        _ => name,
      };

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final minHeight = tightDesktop
        ? 200.0
        : shortDesktop
            ? 300.0
            : compactPhone
                ? 0.0
                : size.width < 600 ? 348.0 : math.min(400.0, size.height * .46);
    final padding = compactPhone
        ? const EdgeInsets.all(16)
        : tightDesktop
            ? const EdgeInsets.symmetric(vertical: 12, horizontal: 32)
            : shortDesktop
                ? const EdgeInsets.symmetric(vertical: 24, horizontal: 40)
                : size.width < 600
                    ? const EdgeInsets.all(20)
                    : EdgeInsets.all((size.width * .04).clamp(24.0, 48.0));
    final phone = size.width < 600;
    final gap = compactPhone || tightDesktop ? 6.0 : phone ? 10.0 : 14.0;
    final total = card.cognitiveAreas.fold(0.0, (sum, area) => sum + area.percentage);
    final cardWidth = math.min(760.0, size.width - (size.width >= 840 ? 212 : 40));
    final compactBars =
        cardWidth - padding.horizontal < 10 * MediaQuery.textScalerOf(context).scale(18) + 72;
    final body = nsText(compactPhone ? 16 : 18, 400, height: compactPhone ? 1.4 : 1.5)
        .copyWith(color: colors.ink);
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(back ? 'Per què' : 'El teu repte',
                style: nsText(22, 650, height: 1.2, tracking: -.018)
                    .copyWith(color: colors.ink)),
          ),
          SizedBox(height: gap),
          if (!back)
            Text(card.recommendation,
                style: nsText(bigTextSize(size), 550, height: 1.35, tracking: -.012)
                    .copyWith(color: colors.ink))
          else ...[
            if (card.reason.trim().isNotEmpty) Text(card.reason, style: body),
            if (card.cognitiveAreas.isNotEmpty) ...[
              SizedBox(height: gap + (phone ? 4 : 10)),
              Text('Mètriques millorades',
                  style: nsText(18, 650, height: 1.2, tracking: -.018)
                      .copyWith(color: colors.ink)),
              SizedBox(height: gap + 4),
              for (final (i, area) in card.cognitiveAreas.indexed) ...[
                if (i > 0) SizedBox(height: phone ? 7 : tightDesktop ? 8 : 14),
                _AreaShare(
                  index: i,
                  name: _areaName(area.name),
                  stacked: compactBars,
                  value: total > 0 ? area.percentage / total : area.percentage / 100,
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _AreaShare extends StatelessWidget {
  const _AreaShare({
    required this.index,
    required this.name,
    required this.value,
    required this.stacked,
  });

  final int index;
  final String name;
  final double value;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    // Spec 3.2: the bars grow from zero, each 70 ms after the one above.
    final delay = Duration(milliseconds: 70 * index);
    final duration = NsDuration.areaBar + delay;
    final bar = TweenAnimationBuilder<double>(
      duration: calm(context) ? Duration.zero : duration,
      curve: Interval(delay.inMilliseconds / duration.inMilliseconds, 1,
          curve: NsCurve.out),
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      builder: (context, fraction, _) => Container(
        height: 10,
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(4)),
        child: FractionallySizedBox(
          widthFactor: fraction,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(4)),
          ),
        ),
      ),
    );
    final number = Text('${(100 * value).toStringAsFixed(0)}%',
        textAlign: TextAlign.end,
        style: nsText(18, 650, height: 1.5).copyWith(color: colors.ink));
    final size = MediaQuery.textScalerOf(context).scale(18);
    final title = Text(name, style: nsText(18, 400, height: 1.5).copyWith(color: colors.ink));
    if (stacked) {
      return Column(children: [
        Row(children: [Expanded(child: title), number]),
        const SizedBox(height: 4),
        bar,
      ]);
    }
    return Row(children: [
      SizedBox(width: 7 * size, child: title),
      const SizedBox(width: 12),
      Expanded(child: bar),
      const SizedBox(width: 12),
      SizedBox(width: 2.6 * size, child: number),
    ]);
  }
}
