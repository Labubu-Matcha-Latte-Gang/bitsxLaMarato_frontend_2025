// The two colours of a QR code: their swatches, the contrast and the sheet
// that changes one. Flutter has no native colour picker.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/contrast.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';
import 'fields.dart';
import 'icons.dart';
import 'ns_dialog.dart';

const _fillName = 'Color de farciment';
const _backName = 'Color de fons';

class ColourChoice extends StatefulWidget {
  const ColourChoice({
    super.key,
    required this.fill,
    required this.back,
    required this.onChanged,
  });

  final Color fill, back;
  final void Function(Color fill, Color back) onChanged;

  @override
  State<ColourChoice> createState() => _ColourChoiceState();
}

class _ColourChoiceState extends State<ColourChoice> {
  final _fillFocus = FocusNode();

  @override
  void dispose() {
    _fillFocus.dispose();
    super.dispose();
  }

  Future<void> _pick(String name, Color current, bool isFill) async {
    // Inside the patient shell this context gives the sheet its 18 px.
    final colour = await showNsDialog<Color>(
      context,
      width: 440,
      builder: (_) => _ColourSheet(name: name, initial: current),
    );
    if (colour == null || !mounted) return;
    widget.onChanged(
        isFill ? colour : widget.fill, isFill ? widget.back : colour);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final ratio = contrastRatio(widget.fill, widget.back);
    final low = ratio < qrMinContrast;
    final inverted = !low && qrIsInverted(widget.fill, widget.back);
    final warn = low || inverted;
    final shown = ratio.toStringAsFixed(1).replaceFirst('.', ',');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 24,
          children: [
            _Swatch(
                name: _fillName,
                colour: widget.fill,
                focusNode: _fillFocus,
                onPressed: () => _pick(_fillName, widget.fill, true)),
            _Swatch(
                name: _backName,
                colour: widget.back,
                onPressed: () => _pick(_backName, widget.back, false)),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          container: true,
          liveRegion: true,
          child: warn
              ? Row(children: [
                  NsIconView(NsIcon.warn, color: c.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        inverted
                            ? 'El color de farciment ha de ser més fosc que el de fons perquè el QR es pugui llegir.'
                            : 'Contrast $shown:1. Cal més contrast perquè el QR es pugui llegir.',
                        style: nsText(15, 550, height: 1.5)
                            .copyWith(color: c.error)),
                  ),
                ])
              : Text('Contrast $shown:1. Es llegeix bé.'),
        ),
        if (warn) ...[
          const SizedBox(height: 12),
          NsButton(
            'Torna als colors originals',
            kind: NsButtonKind.line,
            onPressed: () {
              _fillFocus.requestFocus();
              widget.onChanged(qrDefaultFill, qrDefaultBack);
            },
          ),
        ],
      ],
    );
  }
}

/// What the design's colour input shows: the name above a field of the colour.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.colour,
    required this.onPressed,
    this.focusNode,
  });

  final String name;
  final Color colour;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text(name,
              style: nsText(16, 600, height: 1.5).copyWith(color: c.ink)),
        ),
        const SizedBox(height: 8),
        NsPressable(
          label: '$name ${hexColour(colour)}',
          focusNode: focusNode,
          radius: NsRadius.s,
          onPressed: onPressed,
          builder: (context, _) => Container(
            width: 120,
            height: 52,
            // Where a browser's colour input paints its colour.
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.outline),
              borderRadius: BorderRadius.circular(NsRadius.s),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                  color: colour, border: Border.all(color: c.outline)),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hex field and three sliders; pops the chosen colour.
class _ColourSheet extends StatefulWidget {
  const _ColourSheet({required this.name, required this.initial});

  final String name;
  final Color initial;

  @override
  State<_ColourSheet> createState() => _ColourSheetState();
}

class _ColourSheetState extends State<_ColourSheet> {
  // The colour is kept as typed; the sliders keep their own hue, which a grey
  // would lose on the way back.
  late Color _colour = widget.initial;
  late HSLColor _hsl = HSLColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: hexColour(widget.initial));

  @override
  void initState() {
    super.initState();
    _hex.addListener(_typed);
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _typed() {
    final colour = parseHexColour(_hex.text);
    // The sliders write the field too: that text is the colour already.
    if (colour == null || hexColour(colour) == hexColour(_colour)) return;
    setState(() {
      _colour = colour;
      _hsl = HSLColor.fromColor(colour);
    });
  }

  void _slid(HSLColor hsl) => setState(() {
        _hsl = hsl;
        _colour = hsl.toColor();
        _hex.text = hexColour(_colour);
      });

  Widget _slider(String name, double value, double max, String shown,
          HSLColor Function(double) change) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [Expanded(child: Text(name)), Text(shown)],
            ),
          ),
          MergeSemantics(
            child: Semantics(
              label: name,
              child: Slider(
                value: value,
                max: max,
                // The rest of the track, seen on both grounds.
                inactiveColor: NsColors.of(context).outline,
                semanticFormatterCallback: (_) => shown,
                onChanged: (v) => _slid(change(v)),
              ),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return NsDialog(
      title: widget.name,
      children: [
        ExcludeSemantics(
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: _colour,
              border: Border.all(color: c.outline),
              borderRadius: BorderRadius.circular(NsRadius.s),
            ),
          ),
        ),
        NsTextField(
          label: '#RRGGBB',
          controller: _hex,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
            LengthLimitingTextInputFormatter(7),
          ],
          onSubmitted: (_) => Navigator.pop(context, _colour),
        ),
        _slider('Tonalitat', _hsl.hue, 360, '${_hsl.hue.round()}°',
            _hsl.withHue),
        _slider('Saturació', _hsl.saturation, 1,
            '${(_hsl.saturation * 100).round()}%', _hsl.withSaturation),
        _slider('Lluminositat', _hsl.lightness, 1,
            '${(_hsl.lightness * 100).round()}%', _hsl.withLightness),
      ],
      actions: [
        NsButton('Cancel·lar',
            kind: NsButtonKind.line, onPressed: () => Navigator.pop(context)),
        NsButton('Aplicar', onPressed: () => Navigator.pop(context, _colour)),
      ],
    );
  }
}
