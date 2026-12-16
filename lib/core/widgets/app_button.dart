import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

enum AppButtonKind { filled, tonal, outlined, text }

/// One button for the whole app. 52dp high, 48dp minimum touch target,
/// built-in loading state (disables taps while loading).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = AppButtonKind.filled,
    this.loading = false,
    this.expand = true,
  });

  const AppButton.tonal({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : kind = AppButtonKind.tonal;

  const AppButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : kind = AppButtonKind.outlined;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  }) : kind = AppButtonKind.text;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonKind kind;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final VoidCallback? cb = enabled ? onPressed : null;
    // While loading keep the normal (non-greyed) look; taps do nothing.
    final VoidCallback? shown = loading ? () {} : cb;

    final Widget child = AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fast),
      child: loading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: kind == AppButtonKind.filled
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.primary,
              ),
            )
          : Row(
              key: const ValueKey('label'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: AppSpace.s),
                ],
                Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
    );

    final Widget button = switch (kind) {
      AppButtonKind.filled => FilledButton(onPressed: shown, child: child),
      AppButtonKind.tonal => FilledButton.tonal(onPressed: shown, child: child),
      AppButtonKind.outlined => OutlinedButton(onPressed: shown, child: child),
      AppButtonKind.text => TextButton(onPressed: shown, child: child),
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: loading ? '$label, loading' : label,
      excludeSemantics: true,
      onTap: cb,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
