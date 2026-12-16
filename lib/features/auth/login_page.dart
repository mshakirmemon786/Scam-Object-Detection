import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/navigation.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_text_field.dart';
import '../../theme/app_tokens.dart';
import 'auth_repository.dart';
import 'auth_widgets.dart';
import 'forgot_password_page.dart';
import 'signup_page.dart';
import 'validators.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _busy = false;
  bool _googleBusy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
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
      await auth.signIn(email: _email.text, password: _password.text);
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
      body: AppPage(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.l, AppSpace.xl, AppSpace.l, AppSpace.l),
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthHeader(
                  title: 'Welcome back',
                  subtitle: 'Log in to keep scanning.',
                ),
                const SizedBox(height: AppSpace.xl),
                AppTextField(
                  controller: _email,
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
                  icon: Icons.lock_outline_rounded,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  enabled: !locked,
                  validator: Validators.passwordRequired,
                  onSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: AppButton.text(
                    label: 'Forgot password?',
                    onPressed: locked
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ForgotPasswordPage(
                                  initialEmail: _email.text.trim()),
                            )),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.s),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: AppSpace.m),
                AppButton(
                  label: 'Log in',
                  loading: _busy,
                  onPressed: locked ? null : _submit,
                ),
                const SizedBox(height: AppSpace.l),
                const OrDivider(),
                const SizedBox(height: AppSpace.l),
                GoogleButton(loading: _googleBusy, onPressed: locked ? null : _google),
                const SizedBox(height: AppSpace.l),
                AuthSwitchRow(
                  prompt: 'New to Scaim?',
                  action: 'Create account',
                  onPressed: locked
                      ? () {}
                      : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const SignUpPage())),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
