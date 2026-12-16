import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// Standard modal bottom sheet with drag handle, safe-area and keyboard inset.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpace.m,
        right: AppSpace.m,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpace.m,
      ),
      child: builder(ctx),
    ),
  );
}
