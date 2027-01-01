import 'package:flutter/material.dart';

import '../../../domain/activity_registry.dart';
import '../../../models/activity_models.dart';
import '../../../routing/page_transition.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/game_pictures.dart';

class CatalogueItem {
  const CatalogueItem({
    required this.title,
    required this.description,
    required this.category,
    required this.difficulty,
    required this.isTest,
    this.entry,
    this.route,
    this.id,
  });

  factory CatalogueItem.fromActivity(Activity activity) {
    final entry = lookupActivity(activity.title, id: activity.id);
    return CatalogueItem(
      title: entry?.displayName ?? activity.title,
      description: resolveActivityDescription(activity),
      category: entry?.category ?? activity.activityType,
      difficulty: activity.difficulty,
      isTest: entry?.isTest == true ||
          activity.title.trimLeft().toUpperCase().startsWith('TEST -'),
      entry: entry,
      route: activityRoute(activity),
      id: activity.id,
    );
  }

  factory CatalogueItem.fromEntry(ActivityEntry entry) => CatalogueItem(
        title: entry.displayName,
        description: entry.description,
        category: entry.category,
        difficulty: entry.difficulty,
        isTest: entry.isTest,
        entry: entry,
        route: entry.route,
      );

  final String title;
  final String description;
  final String category;
  final double difficulty;
  final bool isTest;
  final ActivityEntry? entry;

  /// The game it opens.
  final String? route;

  /// The activity a result of that game is sent for.
  final String? id;

  String get pictureKey => entry?.pictureKey ?? '';
  bool get unavailable => entry?.available == false;
}

class ActivityRow extends StatelessWidget {
  const ActivityRow({
    super.key,
    required this.item,
    required this.onPressed,
    required this.demo,
    this.inDialog = false,
    this.last = false,
  });

  final CatalogueItem item;
  final VoidCallback onPressed;
  final bool demo;
  final bool inDialog;
  final bool last;

  /// The row last opened. Only its title flies: two activities may lead to
  /// one game, and a screen may carry a name once.
  static final _opened = ValueNotifier<CatalogueItem?>(null);

  Widget _title(NsColors colors) {
    final title = Text(item.title,
        style: nsText(19, 650, height: 1.5).copyWith(color: colors.ink));
    // A dialog is no page: nothing flies out of it.
    if (inDialog || item.route == null) return title;
    return ValueListenableBuilder(
      valueListenable: _opened,
      child: title,
      builder: (context, opened, title) => identical(opened, item)
          ? SharedName(tag: gameTitleTag(item.route), child: title!)
          : title!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final rawLevel = item.difficulty.toString().replaceAll(RegExp(r'\.0$'), '');
    final suffix = item.unavailable
        ? (demo ? 'No disponible a la demo' : 'Encara no disponible')
        : 'Dificultat ${rawLevel.replaceAll('.', ',')}';
    return NsPressable(
      label: '${item.title}. ${item.description} $suffix',
      onPressed: () {
        _opened.value = item;
        onPressed();
      },
      radius: NsRadius.s,
      builder: (context, hovered) => ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: inDialog ? 14 : 18),
          decoration: BoxDecoration(
            color: hovered ? inDialog ? colors.surface2 : colors.surface : null,
            border: last ? null : Border(bottom: BorderSide(color: colors.line)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final below = MediaQuery.sizeOf(context).width <= NsWidth.listLevelUnderTextMax ||
                  constraints.maxWidth < 490 ||
                  MediaQuery.textScalerOf(context).scale(18) > 24;
              final level = ActivityLevel(item.difficulty);
              final summary = Row(
                children: [
                  GamePicture(item.pictureKey),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _title(colors),
                        const SizedBox(height: 2),
                        Text(item.description,
                            style: nsText(17, 400, height: 27 / 17).copyWith(color: colors.ink2)),
                        if (item.unavailable)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(suffix,
                                style: nsText(15, 600, height: 1.35).copyWith(color: colors.ink)),
                          ),
                      ],
                    ),
                  ),
                  if (!below) ...[const SizedBox(width: 16), level],
                ],
              );
              if (!below) return summary;
              // As in the design: the picture stands beside the text, the
              // level on its own line under the text.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  summary,
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 80, top: 4),
                    child: level,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class ActivityLevel extends StatelessWidget {
  const ActivityLevel(this.difficulty, {super.key});

  final double difficulty;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final level = difficulty <= 1 ? 1 : difficulty <= 3 ? 2 : 3;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 9,
                  height: 9,
                  margin: EdgeInsets.only(right: i == 2 ? 0 : 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.accent, width: 2),
                    color: i < level ? colors.accent : null,
                  ),
                ),
            ],
          ),
        ),
        Text(['Fàcil', 'Mitjana', 'Difícil'][level - 1],
            style: nsText(16, 550, height: 1.5).copyWith(color: colors.ink)),
      ],
    );
  }
}
