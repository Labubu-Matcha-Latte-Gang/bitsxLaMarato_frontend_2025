import 'package:flutter/material.dart';

import '../../../domain/activity_registry.dart';
import '../../../models/activity_models.dart';
import '../../../qa/qa.dart';
import '../../../routing/page_transition.dart';
import '../../../services/activities_api_service.dart';
import '../../../services/session_manager.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/card_fan.dart';
import '../../../widgets/game_pictures.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/ns_dialog.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/state_box.dart';

class RecommendedPage extends StatefulWidget {
  const RecommendedPage({super.key, this.loadActivities});

  final Future<List<Activity>> Function()? loadActivities;

  @override
  State<RecommendedPage> createState() => _RecommendedPageState();
}

class _RecommendedPageState extends State<RecommendedPage> {
  Activity? _activity;
  bool _loading = true;
  bool _failed = false;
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
        _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final load = widget.loadActivities ??
          const ActivitiesApiService().fetchRecommendedActivities;
      final activities = await load();
      if (!mounted) return;
      setState(() {
        _activity = activities
            .where((activity) =>
                !activity.title.toUpperCase().startsWith('TEST -') &&
                lookupActivity(activity.title, id: activity.id)?.isTest != true)
            .firstOrNull;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _openCatalogue() =>
      Navigator.of(context).pushReplacementNamed('/activities');

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 840;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final compactPhone = size.width < 600 && size.height <= 770;
    final horizontal = wide ? 48.0 : 20.0;
    final top = wide ? (shortDesktop ? 12.0 : 20.0) : 12.0;
    final bottom = wide ? (shortDesktop ? 14.0 : 24.0) : 16.0;
    final titleSize = pageTitleSize(size);
    final activity = _activity;

    Widget wrap(Widget child) => Center(
          child: Container(
            constraints: BoxConstraints(maxWidth: 1120 + horizontal * 2),
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: child,
          ),
        );

    final Widget content;
    if (_loading) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Semantics(
              liveRegion: true,
              child: Text('S’està carregant l’activitat…',
                  style: nsText(18, 400, height: 1.5)
                      .copyWith(color: colors.ink2)),
            ),
          ),
          const NsSkeleton(heights: [320]),
        ],
      );
    } else if (_failed) {
      content = StateBox(
        error: true,
        title: 'No s’ha pogut carregar l’activitat recomanada',
        text: 'Comprova la connexió i torna-ho a provar.',
        actions: [
          NsButton('Torna-ho a provar',
              big: true, kind: NsButtonKind.fill, onPressed: _load),
        ],
      );
    } else if (activity == null) {
      content = StateBox(
        title: 'No hi ha activitats recomanades en aquest moment',
        text: 'Mentrestant, en pots triar una del catàleg.',
        actions: [
          NsButton('Totes les activitats',
              big: true, kind: NsButtonKind.fill, onPressed: _openCatalogue),
        ],
      );
    } else {
      content = _Recommendation(
        activity: activity,
        compactPhone: compactPhone,
        onCatalogue: _openCatalogue,
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: top),
            child: wrap(Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(right: 52),
                child: Semantics(
                  header: true,
                  child: Focus(
                    skipTraversal: true,
                    child: Text('Activitat recomanada',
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
            )),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final remaining =
                constraints.viewportMainAxisExtent - constraints.precedingScrollExtent;
            return SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: remaining.clamp(0.0, double.infinity)),
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottom),
                  child: Align(
                    alignment: !_failed && !_loading && activity != null
                        ? Alignment.center
                        : Alignment.topCenter,
                    child: wrap(SizedBox(width: double.infinity, child: content)),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Recommendation extends StatelessWidget {
  const _Recommendation({
    required this.activity,
    required this.compactPhone,
    required this.onCatalogue,
  });

  final Activity activity;
  final bool compactPhone;
  final VoidCallback onCatalogue;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final title = resolveActivityTitle(activity);
    final entry = lookupActivity(activity.title, id: activity.id);
    final route = activityRoute(activity);
    final level = activity.difficulty <= 1 ? 1 : activity.difficulty <= 3 ? 2 : 3;
    final type = entry?.category ?? activity.activityType;
    final muted = nsText(18, 400, height: 1.5).copyWith(color: colors.ink2);
    final regular = nsText(18, 400, height: 1.5).copyWith(color: colors.ink);
    final cardWidth = compactPhone ? 60.0 : (size.width * .13).clamp(92.0, 190.0);
    final twoColumns = size.width >= 760;
    final showArt = entry != null && !(size.width < 600 && size.height <= 710);
    final artwork = entry == null || !showArt
        ? null
        : ExcludeSemantics(
            child: entry.category == 'Memòria'
                ? Padding(
                    padding: EdgeInsets.symmetric(
                        vertical: 10, horizontal: twoColumns ? 24 : 0),
                    child: CardFan(
                      cards: entry.pictureKey == 'memory_monuments'
                          ? const ['eiffel', 'piramides', 'taj-mahal']
                          : const ['aguila', 'leon', 'loro'],
                      width: cardWidth,
                    ),
                  )
                : GamePicture(entry.pictureKey, width: cardWidth),
          );
    final name = Text(title,
        style: nsText((22.4 + size.width * .01).clamp(26.0, 34.0), 650,
                height: 1.2, tracking: -.018)
            .copyWith(color: colors.ink));
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Activitat del dia', style: muted),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: route == null
              ? name
              : SharedName(tag: gameTitleTag(route), child: name),
        ),
        const SizedBox(height: 8),
        Text(resolveActivityDescription(activity), style: regular),
        SizedBox(height: compactPhone ? 12 : 22),
        Wrap(
          spacing: 28,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 7,
              children: [
                Text('Tipus', style: muted),
                Text(type, style: nsText(18, 600, height: 1.5).copyWith(color: colors.ink)),
              ],
            ),
            Wrap(
              spacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Dificultat', style: muted),
                ExcludeSemantics(child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 9, height: 9,
                        margin: EdgeInsets.only(right: i == 2 ? 0 : 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.accent, width: 2),
                          color: i < level ? colors.accent : null,
                        ),
                      ),
                  ],
                )),
                Text(['Fàcil', 'Mitjana', 'Difícil'][level - 1],
                    style: nsText(16, 550, height: 1.5).copyWith(color: colors.ink)),
              ],
            ),
          ],
        ),
        SizedBox(height: compactPhone ? 12 : 26),
        NsButton('Comença l’activitat',
            big: true,
            kind: NsButtonKind.fill,
            onPressed: route == null
                ? () => showNsDialog<void>(
                      context,
                      width: 440,
                      builder: (context) => NsDialog(
                        title: title,
                        children: const [Text('Aquesta activitat no està disponible en aquesta versió.')],
                        actions: [
                          NsButton('Tanca', onPressed: () => Navigator.pop(context)),
                        ],
                      ),
                    )
                : () => Navigator.of(context)
                    .pushNamed(route, arguments: activity.id)),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NsPanel(
          padding: EdgeInsets.all((size.width * .04).clamp(20.0, 56.0)),
          child: artwork == null
              ? details
              : twoColumns
                  ? Row(children: [Expanded(child: details), const SizedBox(width: 40), artwork])
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [details, SizedBox(height: compactPhone ? 10 : 20), Center(child: artwork)],
                    ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(vertical: compactPhone ? 4 : 14),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: NsPressable(
              onPressed: onCatalogue,
              // The design's link is 44 px high.
              builder: (context, _) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  alignment: Alignment.centerLeft,
                  child: Text('Totes les activitats',
                      style: regular.copyWith(
                          color: colors.accent,
                          decoration: TextDecoration.underline)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
