import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../routing/routes.dart';
import '../../../services/demo_mode.dart';
import '../../../services/session_manager.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/icons.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/segmented.dart';
import '../../../widgets/shell/theme_button.dart';
import '../../../widgets/steady_scroll.dart';
import 'login_form.dart';
import 'register_form.dart';

enum AuthTab { login, register }

/// Sign-in and registration screen (`#auth`; D200-215, D504-505, D524, D621-626).
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.initialTab = AuthTab.login});

  final AuthTab initialTab;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  late AuthTab _tab = widget.initialTab;
  int _regStep = 0;
  RegisterRole _regRole = RegisterRole.patient;
  final FocusNode _headingFocus = FocusNode();
  final _scrollController = SteadyScrollController();
  // The layouts differ by window size; what is typed lives in the forms.
  final _loginForm = GlobalKey();
  final _registerForm = GlobalKey();

  /// Sign-ins and registrations on their way: no demo starts meanwhile.
  int _sending = 0;

  void _onSending(bool sending) {
    if (mounted) setState(() => _sending += sending ? 1 : -1);
  }

  void _scrollToTopAndFocusHeading() {
    _headingFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  String get _heading {
    if (_tab == AuthTab.login) return 'Benvingut de nou!';
    if (_regStep == 0) return 'Crea un compte';
    return _regRole == RegisterRole.doctor
        ? 'Registre de metge'
        : 'Registre de pacient';
  }

  @override
  void dispose() {
    _headingFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enterDemo(String role) async {
    await DemoMode.activate(role: role);
    if (!mounted) return;
    final respondedToday =
        SessionManager.profile.value?['already_responded_today'] == true;
    final target = homeRoute(
      SessionManager.kind.value,
      respondedToday: respondedToday,
    );
    Navigator.of(context).pushNamedAndRemoveUntil(target, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.twoColumns;
    final shortWide = wide && size.height <= NsHeight.shortWideMax;
    final compactPhone =
        size.width < NsWidth.tablet && size.height <= NsHeight.shortNarrowMax;
    final sidePadding = wide ? 48.0 : 20.0;
    final headerPadV = (shortWide || compactPhone) ? 6.0 : 14.0;
    final h1Bottom = shortWide
        ? 12.0
        : wide
            ? 24.0
            : 14.0;
    final formTop = compactPhone
        ? 12.0
        : shortWide
            ? 14.0
            : wide
                ? 28.0
                : 20.0;
    final headerHeight = 48.0 + headerPadV * 2;
    final showDemoPanel = wide || _tab == AuthTab.login;

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Focus(
            skipTraversal: true,
            focusNode: _headingFocus,
            child: Text(
              _heading,
              style: nsText(
                authTitleSize(size),
                650,
                height: 1.2,
                tracking: -.018,
              ).copyWith(color: c.ink),
            ),
          ),
        ),
        SizedBox(height: h1Bottom),
        NsSegmented<AuthTab>(
          label: 'Accés',
          options: const {
            AuthTab.login: 'Inicia sessió',
            AuthTab.register: 'Crea un compte',
          },
          value: _tab,
          onChanged: (next) {
            if (next == _tab) return;
            setState(() {
              _tab = next;
              _regStep = 0;
              _regRole = RegisterRole.patient;
            });
            _scrollToTopAndFocusHeading();
          },
        ),
        SizedBox(height: formTop),
        // The public site has no database behind it: nobody can sign in.
        Text(
          'Només funciona la demo: ara no es pot entrar ni crear comptes.',
          style: nsText(16, 400, height: 1.5).copyWith(color: c.warn),
        ),
        SizedBox(height: formTop),
        if (_tab == AuthTab.login)
          LoginForm(key: _loginForm, onSending: _onSending)
        else
          RegisterForm(
            key: _registerForm,
            onSending: _onSending,
            onHeadingChanged: (step, role) {
              setState(() {
                _regStep = step;
                _regRole = role;
              });
              _scrollToTopAndFocusHeading();
            },
          ),
      ],
    );

    final demoPanel = _DemoSidePanel(
      wide: wide,
      window: size,
      onPatient: _sending > 0 ? null : () => _enterDemo('patient'),
      onDoctor: _sending > 0 ? null : () => _enterDemo('doctor'),
    );

    final authContent = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 7, child: leftColumn),
              const SizedBox(width: 64),
              Expanded(flex: 5, child: demoPanel),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              leftColumn,
              if (showDemoPanel) ...[
                const SizedBox(height: 28),
                demoPanel,
              ],
            ],
          );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final paddedBody = !wide
                ? Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 32),
                    child: authContent,
                  )
                : shortWide
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: authContent,
                      )
                    : ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight:
                              math.max(0, constraints.maxHeight - headerHeight),
                        ),
                        child: Align(
                          alignment: Alignment.center,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 48),
                            child: authContent,
                          ),
                        ),
                      );

            return SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(horizontal: sidePadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: headerPadV),
                        child: Row(
                          children: [
                            NsPressable(
                              radius: NsRadius.s,
                              onPressed: () =>
                                  Navigator.of(context).pushNamed('/'),
                              // The design's link is 44 px high.
                              builder: (context, _) => ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 44),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const NsMark(width: 36),
                                    const SizedBox(width: 10),
                                    Text(
                                      'NeuroSight',
                                      style: nsText(19, 700, tracking: -.02)
                                          .copyWith(color: c.ink),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            const ThemeButton(),
                          ],
                        ),
                      ),
                      paddedBody,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoSidePanel extends StatelessWidget {
  const _DemoSidePanel({
    required this.wide,
    required this.window,
    required this.onPatient,
    required this.onDoctor,
  });

  final bool wide;
  final Size window;
  final VoidCallback? onPatient;
  final VoidCallback? onDoctor;

  @override
  Widget build(BuildContext context) {
    final padding = (window.width * 0.03).clamp(20.0, 48.0);
    final compactGap = window.height <= NsHeight.shortNarrowMax
        ? 8.0
        : window.width < NsWidth.entryTwoColumns
            ? 10.0
            : 12.0;

    return Theme(
      data: nsTheme(Brightness.dark),
      child: Builder(
        builder: (darkContext) {
          final dc = NsColors.of(darkContext);
          return NsPanel(
            color: dc.royal,
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Només vols mirar com funciona?',
                    style: nsText(
                      wide ? 22 : 18,
                      650,
                      height: 1.2,
                      tracking: -.018,
                    ).copyWith(color: dc.ink),
                  ),
                ),
                if (wide) ...[
                  const SizedBox(height: 8),
                  Text(
                    'La demo no demana cap compte i fa servir dades de mostra.',
                    style: nsText(16, 400, height: 1.5).copyWith(color: dc.ink2),
                  ),
                  const SizedBox(height: 20),
                  NsEntryButton(
                    'Demo pacient',
                    place: NsEntryPlace.signIn,
                    icon: NsIcon.mic,
                    kind: NsButtonKind.tonal,
                    onPressed: onPatient,
                  ),
                  const SizedBox(height: 12),
                  NsEntryButton(
                    'Demo doctor',
                    place: NsEntryPlace.signIn,
                    icon: NsIcon.steth,
                    kind: NsButtonKind.tonal,
                    onPressed: onDoctor,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: NsEntryButton(
                          'Demo pacient',
                          place: NsEntryPlace.signIn,
                          icon: NsIcon.mic,
                          kind: NsButtonKind.tonal,
                          onPressed: onPatient,
                        ),
                      ),
                      SizedBox(width: compactGap),
                      Expanded(
                        child: NsEntryButton(
                          'Demo doctor',
                          place: NsEntryPlace.signIn,
                          icon: NsIcon.steth,
                          kind: NsButtonKind.tonal,
                          onPressed: onDoctor,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
