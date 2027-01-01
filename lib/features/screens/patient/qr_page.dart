// The patient's report QR: made only when asked for, then coloured in the app
// (D325-331, D460-461, D560, D912-920).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/contrast.dart';
import '../../../qa/qa.dart';
import '../../../services/qr_api_service.dart';
import '../../../services/session_manager.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/announce.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/colour_choice.dart';
import '../../../widgets/ns_tabs.dart';
import '../../../widgets/qr_view.dart';
import '../../../widgets/state_box.dart';

/// How long the server accepts a code.
const qrValidity = Duration(minutes: 10);

enum _Stage { fresh, making, ready, failed }

class QrPage extends StatefulWidget {
  const QrPage({super.key, this.generate});

  /// Answers like [QRApiService.generateQRCode].
  final Future<Map<String, dynamic>> Function()? generate;

  @override
  State<QrPage> createState() => _QrPageState();
}

class _QrPageState extends State<QrPage> {
  _Stage _stage = _Stage.fresh;
  String _code = '';
  Color _fill = qrDefaultFill;
  Color _back = qrDefaultBack;
  int _tab = 0;
  bool _opened = false;
  Timer? _expiry;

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
        _stage = _Stage.making;
      case 'error':
        _stage = _Stage.failed;
      case 'colors':
        _fill = qrLowContrastFill;
        _tab = 1;
        _make();
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  Future<void> _make() async {
    setState(() => _stage = _Stage.making);
    nsAnnounce('S’està generant…');
    final asked = Stopwatch()..start();
    // Black on white once; [QrView] colours it, so a new colour needs no
    // request. The box around it adds to the quiet zone of 2 modules.
    final answer = await (widget.generate ??
        () => QRApiService.generateQRCode(border: 2))();
    if (!mounted) return;
    final code = answer['qr_code'];
    final ok = answer['success'] == true &&
        code is String &&
        code.startsWith('data:image/');
    setState(() {
      _stage = ok ? _Stage.ready : _Stage.failed;
      _code = ok ? code : '';
    });
    // A failure is announced by its box.
    if (ok) nsAnnounce('El codi QR està a punt.');
    // An expired code opens nothing: back to the button that makes a new one.
    // The demo's sample does not expire.
    if (ok && !SessionManager.isDemo) {
      _expiry = Timer(qrValidity - asked.elapsed, () {
        setState(() {
          _stage = _Stage.fresh;
          _code = '';
        });
        nsAnnounce('El codi ha caducat.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.sidebar;
    final shortDesktop = size.width >= 900 && size.height <= 760;
    final compactPhone = size.width < 600 && size.height <= 770;
    final horizontal = wide ? 48.0 : 20.0;
    final top = wide ? (shortDesktop ? 12.0 : 20.0) : 12.0;
    final bottom = wide ? (shortDesktop ? 14.0 : 24.0) : 16.0;
    final titleSize = pageTitleSize(size);

    Widget wrap(Widget child) => Center(
          heightFactor: 1,
          child: Container(
            constraints: BoxConstraints(maxWidth: 1120 + horizontal * 2),
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            width: double.infinity,
            child: child,
          ),
        );

    final body = switch (_stage) {
      _Stage.fresh || _Stage.making => _start(colors),
      _Stage.failed => StateBox(
          error: true,
          title: 'No s’ha pogut generar el codi QR',
          text: 'Comprova la connexió i torna-ho a provar.',
          actions: [NsButton('Torna-ho a provar', onPressed: _make)],
        ),
      _Stage.ready => _ready(colors, size, compactPhone),
    };

    // Lines as a browser lays them out: the room above and below in halves.
    return DefaultTextStyle.merge(
        style: const TextStyle(leadingDistribution: TextLeadingDistribution.even),
        child: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: top),
            child: wrap(Padding(
              padding: const EdgeInsets.only(right: 52),
              child: Semantics(
                header: true,
                child: Focus(
                  skipTraversal: true,
                  child: Text('Informe mèdic',
                      style: nsText(titleSize, 650,
                              height: (compactPhone ? 44 : 48) / titleSize,
                              tracking: -.026)
                          .copyWith(
                              color: colors.ink,
                              leadingDistribution:
                                  TextLeadingDistribution.even)),
                ),
              ),
            )),
          ),
        ),
        // The design centres every state in the room left.
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final remaining = constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent;
            return SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: math.max(0.0, remaining)),
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottom),
                  child: Align(child: wrap(body)),
                ),
              ),
            );
          },
        ),
      ],
    ));
  }

  Widget _start(NsColors colors) {
    final making = _stage == _Stage.making;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 730),
            child: Text(
                'Genera un codi QR perquè el teu metge pugui obrir el teu informe mèdic.',
                style: nsText(19, 400, height: 1.5)
                    .copyWith(color: colors.ink)),
          ),
          const SizedBox(height: 14),
          NsButton(
            making ? 'S’està generant…' : 'Genera el QR',
            big: true,
            onPressed: making ? null : _make,
          ),
        ],
      ),
    );
  }

  Widget _ready(NsColors colors, Size size, bool compactPhone) {
    final columns = size.width >= 900;
    final box = QrView(
      data: _code,
      // Only the demo's code is a sample.
      label: SessionManager.isDemo
          ? 'Codi QR de mostra per a l’informe mèdic'
          : 'Codi QR per a l’informe mèdic',
      fill: _fill,
      back: _back,
      padding: compactPhone ? 12 : (columns ? 28 : 18),
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        NsTabs<int>(
          label: 'Codi QR',
          tabs: const {0: 'Com fer-ho', 1: 'Colors'},
          value: _tab,
          onChanged: (tab) => setState(() => _tab = tab),
        ),
        SizedBox(height: compactPhone ? 10 : 18),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: compactPhone ? 0 : 210),
          child: NsTabPanel(
            index: _tab,
            label: _tab == 0 ? 'Com fer-ho' : 'Colors',
            child: _tab == 0
                ? _how(colors, compactPhone)
                : ColourChoice(
                    fill: _fill,
                    back: _back,
                    onChanged: (fill, back) => setState(() {
                      _fill = fill;
                      _back = back;
                    }),
                  ),
          ),
        ),
      ],
    );
    if (columns) {
      return Row(
        children: [
          SizedBox(width: math.min(460.0, size.height * .54), child: box),
          const SizedBox(width: 72),
          Expanded(child: side),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compactPhone ? 170 : 260),
            child: box,
          ),
        ),
        SizedBox(height: compactPhone ? 10 : 18),
        side,
      ],
    );
  }

  Widget _how(NsColors colors, bool compactPhone) {
    const steps = [
      'Ensenya aquest codi al teu metge.',
      'El metge l’escaneja amb el mòbil.',
      'S’obre el teu informe mèdic.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, step) in steps.indexed) ...[
          if (i > 0) SizedBox(height: compactPhone ? 4 : 10),
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40,
                  child: Text('${i + 1}',
                      style: nsText(20, 700, height: 1.5)
                          .copyWith(color: colors.accent)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(step)),
              ],
            ),
          ),
        ],
        SizedBox(height: compactPhone ? 6 : 14),
        Text(
          SessionManager.isDemo
              ? 'Codi de mostra. No conté dades reals.'
              : 'El codi caduca al cap de 10 minuts.',
          style: nsText(18, 400, height: 1.5).copyWith(color: colors.ink2),
        ),
      ],
    );
  }
}
