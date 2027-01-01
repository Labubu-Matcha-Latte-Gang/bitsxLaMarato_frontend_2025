// The report's QR code for the doctor (D665-666, Spec 4.10).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../domain/contrast.dart';
import '../../../../services/patient_repository.dart';
import '../../../../services/qr_api_service.dart';
import '../../../../services/session_manager.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/colour_choice.dart';
import '../../../../widgets/ns_dialog.dart';
import '../../../../widgets/qr_view.dart';
import '../../../../widgets/state_box.dart';
import '../../patient/qr_page.dart' show qrValidity;
import 'session_dialog.dart';

/// Answers like [QRApiService.generateQRCode].
typedef PatientQr = Future<Map<String, dynamic>> Function(String email);

Future<Map<String, dynamic>> _ask(String email) =>
    QRApiService.generateQRCode(border: 2, patientEmail: email);

/// Asks for the code as it opens: the press that opened it was the request.
/// [colours] shows the colour choice in the demo too, at a low contrast, for a
/// QA build.
Future<void> showPatientQrDialog(
  BuildContext context, {
  required PatientRepository repository,
  required String email,
  PatientQr? generate,
  bool colours = false,
}) {
  final session = repository.session;
  return showNsDialog<void>(
    context,
    builder: (context) => SessionDialog(
      repository: repository,
      session: session,
      child: _Qr(
        current: () => session == repository.session,
        email: email,
        generate: generate ?? _ask,
        colours: colours,
      ),
    ),
  );
}

enum _Stage { making, ready, expired, failed }

class _Qr extends StatefulWidget {
  const _Qr({
    required this.current,
    required this.email,
    required this.generate,
    required this.colours,
  });

  /// Whether the session is still the one the dialog was opened in.
  final bool Function() current;
  final String email;
  final PatientQr generate;
  final bool colours;

  @override
  State<_Qr> createState() => _QrState();
}

class _QrState extends State<_Qr> {
  _Stage _stage = _Stage.making;
  String _code = '';
  late Color _fill = widget.colours ? qrLowContrastFill : qrDefaultFill;
  Color _back = qrDefaultBack;
  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  Future<void> _make() async {
    _stage = _Stage.making;
    if (mounted) setState(() {});
    final asked = Stopwatch()..start();
    Map<String, dynamic> answer;
    try {
      answer = await widget.generate(widget.email);
    } catch (_) {
      // The exception's text may hold the email: never shown.
      answer = const {'success': false};
    }
    if (!mounted || !widget.current()) return;
    final navigator = Navigator.of(context);
    if (coveredByPage(navigator)) {
      final route = ModalRoute.of(context);
      if (route != null) navigator.removeRoute(route);
      return;
    }
    final code = answer['qr_code'];
    final ok = answer['success'] == true &&
        code is String &&
        code.startsWith('data:image/');
    setState(() {
      _stage = ok ? _Stage.ready : _Stage.failed;
      _code = ok ? code : '';
    });
    // Making and a failure are said by the dialog's own live texts.
    if (ok) nsAnnounce('El codi QR està a punt.');
    // An expired code opens nothing. The demo's sample does not expire.
    if (ok && !SessionManager.isDemo) {
      _expiry = Timer(qrValidity - asked.elapsed, () {
        setState(() {
          _stage = _Stage.expired;
          _code = '';
        });
        nsAnnounce('El codi ha caducat.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final demo = SessionManager.isDemo;
    final muted = TextStyle(color: c.ink2);
    return NsDialog(
      title: 'Codi QR de l’informe',
      children: [
        ...switch (_stage) {
          _Stage.making => [
              Semantics(
                container: true,
                liveRegion: true,
                child: Text('S’està generant…',
                    style: nsText(16, 400, height: 1.5).merge(muted)),
              ),
            ],
          _Stage.failed => [
              StateBox(
                error: true,
                title: 'No s’ha pogut generar el codi QR',
                text: 'Comprova la connexió i torna-ho a provar.',
                actions: [NsButton('Torna-ho a provar', onPressed: _make)],
              ),
            ],
          _Stage.expired => [
              Text('El codi caduca al cap de 10 minuts.', style: muted),
              Align(child: NsButton('Genera el QR', onPressed: _make)),
            ],
          _Stage.ready => [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: QrView(
                    data: _code,
                    label: demo
                        ? 'Codi QR de mostra per a l’informe mèdic'
                        : 'Codi QR per a l’informe mèdic',
                    fill: _fill,
                    back: _back,
                    padding: size.width >= NsWidth.twoColumns
                        ? 28
                        : size.width < NsWidth.tablet &&
                                size.height <= NsHeight.shortNarrowMax
                            ? 12
                            : 18,
                  ),
                ),
              ),
              if (!demo || widget.colours)
                ColourChoice(
                  fill: _fill,
                  back: _back,
                  onChanged: (fill, back) => setState(() {
                    _fill = fill;
                    _back = back;
                  }),
                ),
              Text(
                  demo
                      ? 'Codi de mostra. No conté dades reals.'
                      : 'El codi caduca al cap de 10 minuts.',
                  style: muted),
            ],
        },
      ],
      actions: [
        NsButton('Tanca',
            autofocus: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
