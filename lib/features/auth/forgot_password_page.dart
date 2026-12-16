import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_text_field.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import 'auth_repository.dart';
import 'auth_widgets.dart';
import 'validators.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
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
      await auth.sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: AppPage(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.l),
        child: AnimatedSwitcher(
          duration: AppMotion.of(context),
          child: _sent ? _buildSent(context) : _buildForm(context),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        key: const ValueKey('form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthHeader(
            title: 'Reset password',
            subtitle:
                'Enter your email and we will send you a link to choose a new password.',
          ),
          const SizedBox(height: AppSpace.xl),
          AppTextField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
            validator: Validators.email,
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.m),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: AppSpace.l),
          AppButton(
            label: 'Send reset link',
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildSent(BuildContext context) {
    return Column(
      key: const ValueKey('sent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.xl),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.scheme.primaryContainer,
            ),
            child: Icon(Icons.mark_email_read_rounded,
                size: 40, color: context.scheme.primary),
          ),
        ),
        const SizedBox(height: AppSpace.l),
        Text('Check your email',
            textAlign: TextAlign.center,
            style: context.text.headlineMedium),
        const SizedBox(height: AppSpace.s),
        Text(
          'If an account exists for ${_email.text.trim()}, a password reset link is on its way. It may take a minute; check spam too.',
          textAlign: TextAlign.center,
          style:
              context.text.bodyLarge?.copyWith(color: context.appColors.muted),
        ),
        const SizedBox(height: AppSpace.xl),
        AppButton(
          label: 'Back to log in',
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.text(
          label: 'Use a different email',
          onPressed: () => setState(() => _sent = false),
        ),
      ],
    );
  }
}
