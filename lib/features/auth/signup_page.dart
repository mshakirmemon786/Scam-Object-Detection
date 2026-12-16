import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/navigation.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_text_field.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../settings/privacy_page.dart';
import 'auth_repository.dart';
import 'auth_widgets.dart';
import 'validators.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _busy = false;
  bool _googleBusy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    for (final f in [_emailFocus, _passwordFocus, _confirmFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final auth = AppScope.of(context).auth;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.signUp(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (mounted) popToRoot(context);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    FocusScope.of(context).unfocus();
    final auth = AppScope.of(context).auth;
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      await auth.signInWithGoogle();
      if (mounted) popToRoot(context);
    } on AuthFailure catch (e) {
      if (mounted && !e.cancelled) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _busy || _googleBusy;
    return Scaffold(
      appBar: AppBar(),
      body: AppPage(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.l),
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthHeader(
                  title: 'Create your account',
                  subtitle: 'It takes less than a minute.',
                ),
                const SizedBox(height: AppSpace.xl),
                AppTextField(
                  controller: _name,
                  label: 'Name',
                  icon: Icons.person_outline_rounded,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  enabled: !locked,
                  validator: Validators.name,
                  onSubmitted: (_) => _emailFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpace.m),
                AppTextField(
                  controller: _email,
                  focusNode: _emailFocus,
                  label: 'Email',
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !locked,
                  validator: Validators.email,
                  onSubmitted: (_) => _passwordFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpace.m),
                AppTextField(
                  controller: _password,
                  focusNode: _passwordFocus,
                  label: 'Password',
                  hint: '8+ characters, a letter and a number',
                  icon: Icons.lock_outline_rounded,
                  obscure: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !locked,
                  validator: Validators.newPassword,
                  onSubmitted: (_) => _confirmFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpace.m),
                AppTextField(
                  controller: _confirm,
                  focusNode: _confirmFocus,
                  label: 'Repeat password',
                  icon: Icons.lock_outline_rounded,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  enabled: !locked,
                  validator: Validators.confirmPassword(() => _password.text),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.m),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: AppSpace.l),
                AppButton(
                  label: 'Create account',
                  loading: _busy,
                  onPressed: locked ? null : _submit,
                ),
                const SizedBox(height: AppSpace.m),
                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('By continuing you accept our ',
                          style: context.text.bodySmall),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const PrivacyPage())),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Privacy Policy',
                            style: context.text.bodySmall?.copyWith(
                              color: context.scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.s),
                const OrDivider(),
                const SizedBox(height: AppSpace.l),
                GoogleButton(
                    loading: _googleBusy, onPressed: locked ? null : _google),
                const SizedBox(height: AppSpace.l),
                AuthSwitchRow(
                  prompt: 'Already have an account?',
                  action: 'Log in',
                  onPressed: locked ? () {} : () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
