import 'package:flutter/material.dart';

import '../../../models/patient_models.dart';
import '../../../routing/routes.dart';
import '../../../services/api_service.dart';
import '../../../services/demo_mode.dart';
import '../../../services/navigation_service.dart';
import '../../../services/session_manager.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/announce.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/fields.dart';
import '../../../widgets/icons.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Sign-in form (`#auth` in the design; D762-778, Spec 4.2, Plan T16).
class LoginForm extends StatefulWidget {
  const LoginForm({super.key, this.onSending});

  /// Told true when a sign-in is sent and false when it is over.
  final ValueChanged<bool>? onSending;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  String? _emailError;
  String? _passwordError;
  String? _serverError;
  String? _sessionMessage;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _sessionMessage = NavigationService.takeMessage();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _validate() {
    final emailBad = !_emailPattern.hasMatch(_emailController.text.trim());
    final passwordBad = _passwordController.text.isEmpty;
    setState(() {
      _emailError =
          emailBad ? 'Escriu un email vàlid, com nom@exemple.cat.' : null;
      _passwordError = passwordBad ? 'Escriu la contrasenya.' : null;
    });
    if (emailBad) {
      nsFocusError(_emailFocus, _emailError!);
    } else if (passwordBad) {
      nsFocusError(_passwordFocus, _passwordError!);
    }
    return !emailBad && !passwordBad;
  }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() {
      _serverError = null;
      _sessionMessage = null;
    });
    if (!_validate()) return;

    setState(() => _sending = true);
    // Kept: the form can be gone before the answer.
    final onSending = widget.onSending;
    onSending?.call(true);
    try {
      // Sign-in always ends any active demo before hitting the real API.
      if (DemoMode.isActive || SessionManager.isDemo) {
        await DemoMode.deactivate();
      }
      final response = await ApiService.loginUser(
        LoginRequest(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        ),
      );
      final userData = await SessionManager.getUserData();
      final kind = SessionManager.kind.value != SessionKind.none
          ? SessionManager.kind.value
          : SessionManager.kindOf(userData);
      final target = homeRoute(
        kind,
        respondedToday: response.alreadyRespondedToday,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(target, (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _serverError = e.statusCode == 0
            ? 'No s’ha pogut connectar. Comprova la connexió i torna-ho a provar.'
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serverError =
            'No s’ha pogut connectar. Comprova la connexió i torna-ho a provar.';
      });
    } finally {
      onSending?.call(false);
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.twoColumns;
    final shortWide = wide && size.height <= NsHeight.shortWideMax;
    final compactPhone =
        size.width < NsWidth.tablet && size.height <= NsHeight.shortNarrowMax;
    final gap = compactPhone
        ? 8.0
        : shortWide
            ? 10.0
            : wide
                ? 20.0
                : 14.0;
    final message = _serverError ?? _sessionMessage;
    final messageColor = _serverError != null ? c.error : c.warn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        NsTextField(
          label: 'Email',
          controller: _emailController,
          focusNode: _emailFocus,
          error: _emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onSubmitted: (_) => _passwordFocus.requestFocus(),
        ),
        SizedBox(height: gap),
        NsTextField(
          label: 'Contrasenya',
          controller: _passwordController,
          focusNode: _passwordFocus,
          error: _passwordError,
          password: true,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => _submit(),
        ),
        // Always keep the live region mounted so screen readers announce updates.
        Semantics(
          liveRegion: true,
          container: true,
          child: message == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: EdgeInsets.only(top: gap),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: NsIconView(
                          NsIcon.warn,
                          size: 20,
                          color: messageColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          message,
                          style: nsText(15, 550, height: 1.5)
                              .copyWith(color: messageColor),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        SizedBox(height: gap),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: double.infinity,
              child: NsButton(
                'Inicia sessió',
                kind: NsButtonKind.fill,
                big: true,
                onPressed: _sending ? null : _submit,
              ),
            ),
            if (_sending)
              Positioned(
                right: 20,
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.ink2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
