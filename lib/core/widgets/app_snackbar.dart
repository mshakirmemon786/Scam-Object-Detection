import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Consistent snackbar. Errors use the error container colors.
class AppSnackbar {
  AppSnackbar._();

  static void show(BuildContext context, String message,
      {bool error = false, SnackBarAction? action}) {
    final scheme = context.scheme;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                color: error ? scheme.error : context.appColors.success,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
          action: action,
          duration: const Duration(seconds: 4),
        ),
      );
  }
}
