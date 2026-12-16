import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import 'app_button.dart';

class _StateView extends StatelessWidget {
  const _StateView({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.tone,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    final color = tone ?? scheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.l),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.12),
                ),
                child: Icon(icon, size: 40, color: color),
              ),
              const SizedBox(height: AppSpace.l),
              Text(title,
                  textAlign: TextAlign.center, style: context.text.titleLarge),
              const SizedBox(height: AppSpace.s),
              Text(message,
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge
                      ?.copyWith(color: context.appColors.muted)),
              if (actionLabel != null) ...[
                const SizedBox(height: AppSpace.l),
                AppButton(label: actionLabel!, onPressed: onAction),
              ],
              if (secondaryLabel != null) ...[
                const SizedBox(height: AppSpace.s),
                AppButton.text(
                    label: secondaryLabel!, onPressed: onSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Nothing to show (e.g. "no objects found").
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.search_off_rounded,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _StateView(
        icon: icon,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      );
}

/// Something failed. Always offer a way forward.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.error_outline_rounded,
    this.actionLabel = 'Try again',
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => _StateView(
        icon: icon,
        title: title,
        message: message,
        actionLabel: onAction == null ? null : actionLabel,
        onAction: onAction,
        secondaryLabel: secondaryLabel,
        onSecondary: onSecondary,
        tone: context.scheme.error,
      );
}

/// A permission was denied.
class PermissionDeniedState extends StatelessWidget {
  const PermissionDeniedState({
    super.key,
    required this.title,
    required this.message,
    required this.permanentlyDenied,
    required this.onRequest,
    required this.onOpenSettings,
    this.icon = Icons.no_photography_rounded,
  });

  final String title;
  final String message;
  final bool permanentlyDenied;
  final VoidCallback onRequest;
  final VoidCallback onOpenSettings;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _StateView(
        icon: icon,
        title: title,
        message: message,
        actionLabel: permanentlyDenied ? 'Open settings' : 'Allow access',
        onAction: permanentlyDenied ? onOpenSettings : onRequest,
        tone: context.appColors.muted,
      );
}

/// Centered spinner with optional caption.
class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (message != null) ...[
            const SizedBox(height: AppSpace.m),
            Text(message!,
                style: context.text.bodyLarge
                    ?.copyWith(color: context.appColors.muted)),
          ],
        ],
      ),
    );
  }
}
