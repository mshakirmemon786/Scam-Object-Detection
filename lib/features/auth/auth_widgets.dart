import 'package:flutter/material.dart';

import '../../core/widgets/app_button.dart';
import '../../core/widgets/brand_mark.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BrandMark(size: 56),
        const SizedBox(height: AppSpace.l),
        Semantics(
          header: true,
          child: Text(title, style: context.text.displaySmall),
        ),
        const SizedBox(height: AppSpace.s),
        Text(
          subtitle,
          style:
              context.text.bodyLarge?.copyWith(color: context.appColors.muted),
        ),
      ],
    );
  }
}

/// Inline, readable error under the form.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: AppRadius.controlBr,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded,
                color: scheme.onErrorContainer, size: 20),
            const SizedBox(width: AppSpace.s + 4),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium
                    ?.copyWith(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
          child: Text('or',
              style: context.text.bodyMedium
                  ?.copyWith(color: context.appColors.muted)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed, this.loading = false});

  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Continue with Google',
      excludeSemantics: true,
      onTap: loading ? null : onPressed,
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: loading ? null : onPressed,
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/images/google_g.png',
                        width: 22, height: 22),
                    const SizedBox(width: AppSpace.s + 4),
                    const Flexible(
                      child: Text(
                        'Continue with Google',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Bottom line like "New here? Create account".
class AuthSwitchRow extends StatelessWidget {
  const AuthSwitchRow({
    super.key,
    required this.prompt,
    required this.action,
    required this.onPressed,
  });

  final String prompt;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prompt,
            style: context.text.bodyLarge
                ?.copyWith(color: context.appColors.muted)),
        AppButton.text(label: action, onPressed: onPressed),
      ],
    );
  }
}
