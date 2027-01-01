import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/patient_models.dart';
import '../../../routing/routes.dart';
import '../../../services/api_service.dart';
import '../../../services/demo_mode.dart';
import '../../../services/session_manager.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/announce.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/fields.dart';
import '../../../widgets/focus_ring.dart';
import '../../../widgets/icons.dart';
import '../register/patient_registration_service.dart';

enum RegisterRole { patient, doctor }

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _passwordPattern = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$');

/// Multi-step registration form (`#auth/register` and `#auth/details`;
/// D206-215, D522, D524, D762-778, Spec 4.2, Plan T17).
class RegisterForm extends StatefulWidget {
  const RegisterForm({
    super.key,
    required this.onHeadingChanged,
    this.onSending,
  });

  /// Told true when a registration is sent and false when it is over.
  final ValueChanged<bool>? onSending;

  final void Function(int step, RegisterRole role) onHeadingChanged;

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  RegisterRole _role = RegisterRole.patient;
  int _step = 0;

  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _dxController = TextEditingController();
  final _txController = TextEditingController();

  final _nameFocus = FocusNode();
  final _surnameFocus = FocusNode();
  final _genderFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _ageFocus = FocusNode();
  final _heightFocus = FocusNode();
  final _weightFocus = FocusNode();
  final _dxFocus = FocusNode();
  final _txFocus = FocusNode();

  String? _gender;

  String? _nameError;
  String? _surnameError;
  String? _genderError;
  String? _emailError;
  String? _passwordError;
  String? _ageError;
  String? _heightError;
  String? _weightError;
  String? _dxError;
  String? _txError;
  String? _serverError;
  bool _sending = false;

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _dxController.dispose();
    _txController.dispose();
    _nameFocus.dispose();
    _surnameFocus.dispose();
    _genderFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _ageFocus.dispose();
    _heightFocus.dispose();
    _weightFocus.dispose();
    _dxFocus.dispose();
    _txFocus.dispose();
    super.dispose();
  }

  void _setStep(int next) {
    setState(() {
      _step = next;
      _serverError = null;
    });
    widget.onHeadingChanged(next, _role);
  }

  void _goBack() {
    if (_sending || _step <= 0) return;
    _setStep(_step - 1);
  }

  bool _validateStep1() {
    final nameBad = _nameController.text.trim().isEmpty;
    final surnameBad = _surnameController.text.trim().isEmpty;
    final sexBad = _role == RegisterRole.doctor &&
        (_gender != 'male' && _gender != 'female');
    final emailBad = !_emailPattern.hasMatch(_emailController.text.trim());
    final pwBad = !_passwordPattern.hasMatch(_passwordController.text);

    setState(() {
      _nameError = nameBad ? 'Escriu el nom.' : null;
      _surnameError = surnameBad ? 'Escriu els cognoms.' : null;
      _genderError = sexBad ? 'Selecciona el sexe.' : null;
      _emailError =
          emailBad ? 'Escriu un email vàlid, com nom@exemple.cat.' : null;
      _passwordError = pwBad
          ? 'Calen 8 caràcters o més, amb majúscula, minúscula i número.'
          : null;
    });

    if (nameBad) {
      nsFocusError(_nameFocus, _nameError!);
    } else if (surnameBad) {
      nsFocusError(_surnameFocus, _surnameError!);
    } else if (sexBad) {
      nsFocusError(_genderFocus, _genderError!);
    } else if (emailBad) {
      nsFocusError(_emailFocus, _emailError!);
    } else if (pwBad) {
      nsFocusError(_passwordFocus, _passwordError!);
    }

    return !nameBad && !surnameBad && !sexBad && !emailBad && !pwBad;
  }

  /// The number as typed, with a decimal point or comma; null when it is none.
  static double? _decimal(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  bool _validatePatientStep2() {
    final sexBad = _gender != 'male' && _gender != 'female';
    final age = int.tryParse(_ageController.text.trim());
    final ageBad = age == null || age < 0 || age > 120;
    final height = _decimal(_heightController.text);
    final heightBad = height == null || height < 50 || height > 250;
    final weight = _decimal(_weightController.text);
    final weightBad = weight == null || weight < 20 || weight > 350;
    final dxBad = _dxController.text.trim().isEmpty;
    final txBad = _txController.text.trim().isEmpty;

    setState(() {
      _genderError = sexBad ? 'Selecciona el sexe.' : null;
      _ageError = ageBad ? 'Escriu l’edat en anys.' : null;
      _heightError = heightBad ? 'Escriu l’alçada en centímetres.' : null;
      _weightError = weightBad ? 'Escriu el pes en quilos.' : null;
      _dxError = dxBad ? 'Escriu el diagnòstic.' : null;
      _txError = txBad ? 'Escriu el tractament.' : null;
    });

    if (sexBad) {
      nsFocusError(_genderFocus, _genderError!);
    } else if (ageBad) {
      nsFocusError(_ageFocus, _ageError!);
    } else if (heightBad) {
      nsFocusError(_heightFocus, _heightError!);
    } else if (weightBad) {
      nsFocusError(_weightFocus, _weightError!);
    } else if (dxBad) {
      nsFocusError(_dxFocus, _dxError!);
    } else if (txBad) {
      nsFocusError(_txFocus, _txError!);
    }

    return !sexBad &&
        !ageBad &&
        !heightBad &&
        !weightBad &&
        !dxBad &&
        !txBad;
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (_step == 0) {
      _setStep(1);
      return;
    }
    setState(() => _serverError = null);

    if (_step == 1) {
      if (!_validateStep1()) return;
      if (_role == RegisterRole.patient) {
        _setStep(2);
        return;
      }
      await _submitDoctor();
      return;
    }

    if (!_validatePatientStep2()) return;
    await _submitPatient();
  }

  Future<void> _submitDoctor() async {
    setState(() => _sending = true);
    // Kept: the form can be gone before the answer.
    final onSending = widget.onSending;
    onSending?.call(true);
    try {
      if (DemoMode.isActive || SessionManager.isDemo) {
        await DemoMode.deactivate();
      }
      final request = DoctorRegistrationRequest(
        name: _nameController.text.trim(),
        surname: _surnameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        gender: _gender!.trim(),
        patients: const [],
      );
      await ApiService.registerDoctor(request);
      final target = homeRoute(
        SessionManager.kind.value != SessionKind.none
            ? SessionManager.kind.value
            : SessionKind.doctor,
        respondedToday: false,
      );
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(target, (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _serverError =
          'No s’ha pogut connectar. Comprova la connexió i torna-ho a provar.');
    } finally {
      onSending?.call(false);
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _submitPatient() async {
    setState(() => _sending = true);
    // Kept: the form can be gone before the answer.
    final onSending = widget.onSending;
    onSending?.call(true);
    try {
      if (DemoMode.isActive || SessionManager.isDemo) {
        await DemoMode.deactivate();
      }
      final formData = PatientRegistrationFormData(
        name: _nameController.text.trim(),
        surname: _surnameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        ailments: _dxController.text.trim(),
        gender: _gender!.trim(),
        age: int.parse(_ageController.text.trim()),
        treatments: _txController.text.trim(),
        heightCm: _decimal(_heightController.text)!,
        weightKg: _decimal(_weightController.text)!,
        doctors: const [],
      );
      final result = await const PatientRegistrationService().register(formData);
      if (!mounted) return;
      if (result is PatientRegistrationSuccess) {
        final target = homeRoute(
          SessionManager.kind.value != SessionKind.none
              ? SessionManager.kind.value
              : SessionKind.patient,
          respondedToday: false,
        );
        Navigator.of(context).pushNamedAndRemoveUntil(target, (_) => false);
      } else if (result is PatientRegistrationFailure) {
        setState(() => _serverError = result.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serverError =
            'S’ha produït un error inesperat en processar el registre.';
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
    final twoColGap = wide ? 20.0 : gap;

    if (_step == 0) {
      final cards = [
        _RoleCard(
          title: 'Soc pacient',
          subtitle: 'Gravaré la veu, faré activitats i un diari.',
          selected: _role == RegisterRole.patient,
          onSelected: () => setState(() => _role = RegisterRole.patient),
        ),
        _RoleCard(
          title: 'Soc metge',
          subtitle: 'Faré el seguiment dels meus pacients.',
          selected: _role == RegisterRole.doctor,
          onSelected: () => setState(() => _role = RegisterRole.doctor),
        ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            label: 'Com faràs servir NeuroSight?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Text(
                    'Com faràs servir NeuroSight?',
                    style: nsText(16, 600, height: 1.5).copyWith(color: c.ink),
                  ),
                ),
                const SizedBox(height: 12),
                if (size.width >= NsWidth.tablet)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 12),
                        Expanded(child: cards[1]),
                      ],
                    ),
                  )
                else ...[
                  cards[0],
                  const SizedBox(height: 12),
                  cards[1],
                ],
              ],
            ),
          ),
          SizedBox(height: gap),
          SizedBox(
            width: double.infinity,
            child: NsButton(
              'Continua',
              kind: NsButtonKind.fill,
              big: true,
              onPressed: _submit,
            ),
          ),
        ],
      );
    }

    final isDoctor = _role == RegisterRole.doctor;
    final totalSteps = isDoctor ? 1 : 2;
    final isFinalStep = isDoctor || _step == 2;
    final primaryLabel = isFinalStep ? 'Crea el compte' : 'Continua';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Pas $_step de $totalSteps',
          style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2),
        ),
        SizedBox(height: gap),
        if (_step == 1) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: NsTextField(
                  label: 'Nom',
                  controller: _nameController,
                  focusNode: _nameFocus,
                  error: _nameError,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.givenName],
                  onSubmitted: (_) => _surnameFocus.requestFocus(),
                ),
              ),
              SizedBox(width: twoColGap),
              Expanded(
                child: NsTextField(
                  label: 'Cognoms',
                  controller: _surnameController,
                  focusNode: _surnameFocus,
                  error: _surnameError,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.familyName],
                  onSubmitted: (_) => (isDoctor ? _genderFocus : _emailFocus)
                      .requestFocus(),
                ),
              ),
            ],
          ),
          if (isDoctor) ...[
            SizedBox(height: gap),
            NsSelect<String>(
              label: 'Sexe',
              placeholder: 'Selecciona',
              options: const {'female': 'Dona', 'male': 'Home'},
              value: _gender,
              focusNode: _genderFocus,
              error: _genderError,
              onChanged: (value) => setState(() => _gender = value),
            ),
          ],
          SizedBox(height: gap),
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
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _submit(),
          ),
          SizedBox(height: math.max(4, gap - 12)),
          Text(
            '8 caràcters o més, amb majúscula, minúscula i número.',
            style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2),
          ),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: NsSelect<String>(
                  label: 'Sexe',
                  placeholder: 'Selecciona',
                  options: const {'female': 'Dona', 'male': 'Home'},
                  value: _gender,
                  focusNode: _genderFocus,
                  error: _genderError,
                  onChanged: (value) => setState(() => _gender = value),
                ),
              ),
              SizedBox(width: twoColGap),
              Expanded(
                child: NsTextField(
                  label: 'Edat',
                  controller: _ageController,
                  focusNode: _ageFocus,
                  error: _ageError,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _heightFocus.requestFocus(),
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: NsTextField(
                  label: 'Alçada (cm)',
                  controller: _heightController,
                  focusNode: _heightFocus,
                  error: _heightError,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _weightFocus.requestFocus(),
                ),
              ),
              SizedBox(width: twoColGap),
              Expanded(
                child: NsTextField(
                  label: 'Pes (kg)',
                  controller: _weightController,
                  focusNode: _weightFocus,
                  error: _weightError,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _dxFocus.requestFocus(),
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          NsTextField(
            label: 'Diagnòstic',
            controller: _dxController,
            focusNode: _dxFocus,
            error: _dxError,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _txFocus.requestFocus(),
          ),
          SizedBox(height: gap),
          NsTextField(
            label: 'Tractament',
            controller: _txController,
            focusNode: _txFocus,
            error: _txError,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
        ],
        Semantics(
          liveRegion: true,
          container: true,
          child: _serverError == null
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
                          color: c.error,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _serverError!,
                          style: nsText(15, 550, height: 1.5)
                              .copyWith(color: c.error),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        SizedBox(height: gap),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              NsButton(
                'Enrere',
                kind: NsButtonKind.line,
                big: true,
                onPressed: _sending ? null : _goBack,
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  NsButton(
                    primaryLabel,
                    kind: NsButtonKind.fill,
                    big: true,
                    onPressed: _sending ? null : _submit,
                  ),
                  if (_sending)
                    Positioned(
                      right: 14,
                      child: ExcludeSemantics(
                        child: SizedBox(
                          width: 18,
                          height: 18,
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
          ),
        ),
      ],
    );
  }
}

class _RoleCard extends StatefulWidget {
  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onSelected;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final still = calm(context);

    void activate(Intent _) => widget.onSelected();

    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: widget.selected,
        selected: widget.selected,
        onTap: widget.onSelected,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: activate),
            ButtonActivateIntent:
                CallbackAction<ButtonActivateIntent>(onInvoke: activate),
          },
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          onShowHoverHighlight: (v) => setState(() => _hovered = v),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.onSelected,
            child: FocusRing(
              show: _focused,
              radius: NsRadius.m,
              offset: 3,
              child: AnimatedContainer(
                duration: still ? Duration.zero : NsDuration.hoverFill,
                padding: EdgeInsets.all(widget.selected ? 19 : 20),
                decoration: BoxDecoration(
                  color: widget.selected
                      ? c.accentSoft
                      : _hovered
                          ? c.surface2
                          : null,
                  border: Border.all(
                    color: widget.selected ? c.accent : c.outline,
                    width: widget.selected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(NsRadius.m),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.selected ? c.accent : c.outline,
                            width: 2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: widget.selected
                            ? Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: c.accent,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            style: nsText(19, 650, height: 1.2)
                                .copyWith(color: c.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.subtitle,
                            style: nsText(16, 400, height: 1.5)
                                .copyWith(color: c.ink2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
