import 'package:flutter/widgets.dart';

import '../features/auth/auth_repository.dart';
import '../settings/app_settings.dart';
import '../theme/theme_controller.dart';

/// Everything screens need from the outside, injected once at the root so
/// that tests can swap in fakes.
class AppServices {
  const AppServices({
    required this.auth,
    required this.theme,
    required this.settings,
  });

  final AuthRepository auth;
  final ThemeController theme;
  final AppSettings settings;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above this widget');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope old) => services != old.services;
}
