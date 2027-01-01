import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/focus_ring.dart';
import '../../../../widgets/shell/doctor_shell.dart';

/// The names of the nine speech metrics the backend stores (Spec 5.1).
const speechMetrics = {
  'topic_adherence': 'Adherència al tema',
  'global_coherence': 'Coherència global',
  'semantic_drift': 'Desviació semàntica',
  'idea_density': 'Densitat d’idees',
  'avg_sentence_length': 'Longitud mitjana de frase',
  'sentence_count': 'Nombre de frases',
  'noun_count': 'Freqüència de substantius',
  'pronoun_count': 'Freqüència de pronoms',
  'pronoun_noun_ratio': 'Ràtio pronom/substantiu',
};

/// "6", "0,70", "12,4" (D957).
String formatMetric(double value) {
  if (value.abs() < 1) return decimalComma(value, decimals: 2);
  if (value == value.roundToDouble()) return '${value.round()}';
  return decimalComma(value);
}

/// A panel's section title; 18 px on phones (D527).
class PanelHeading extends StatelessWidget {
  const PanelHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(text,
            style: nsText(
                    MediaQuery.sizeOf(context).width < NsWidth.tablet ? 18 : 22,
                    650,
                    height: 1.2,
                    tracking: -.018)
                .copyWith(color: NsColors.of(context).ink)),
      );
}

/// Secondary text, smaller on short phones (D346, D570).
TextStyle panelSmall(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final tiny = size.width < NsWidth.tablet &&
      size.height <= NsHeight.recoFanHiddenMax;
  return nsText(tiny ? 14 : 15, 400, height: tiny ? 1.35 : 1.5)
      .copyWith(color: NsColors.of(context).ink2);
}

/// What fills the tab panel and scrolls in it. It takes the keyboard focus, so
/// that the arrow keys scroll it.
class PanelScroll extends StatefulWidget {
  const PanelScroll({super.key, required this.child, this.fill = false});

  final Widget child;

  /// The child gets the whole height when it is lower than the panel.
  final bool fill;

  @override
  State<PanelScroll> createState() => _PanelScrollState();
}

class _PanelScrollState extends State<PanelScroll> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final child = Focus(
      onFocusChange: (value) => setState(() => _focused = value &&
          FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional),
      // The patient page's room below its last line.
      child: Padding(
        padding: EdgeInsets.only(
            bottom: DoctorShell.contentPadding(MediaQuery.sizeOf(context),
                    detail: true)
                .bottom),
        child: widget.child,
      ),
    );
    return FocusRing(
      show: _focused,
      radius: NsRadius.s,
      child: CustomScrollView(slivers: [
        if (widget.fill)
          SliverFillRemaining(hasScrollBody: false, child: child)
        else
          SliverToBoxAdapter(child: child),
      ]),
    );
  }
}
