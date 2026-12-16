import 'package:flutter/material.dart';

/// Pops everything above the root gate (used after sign in / sign out so no
/// old screen stays on the back stack).
void popToRoot(BuildContext context) {
  Navigator.of(context).popUntil((r) => r.isFirst);
}
