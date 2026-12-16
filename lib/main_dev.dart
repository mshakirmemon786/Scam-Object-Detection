// Development entry point: runs the real UI with an in-memory FAKE auth
// (no Firebase, no network). Used for screenshots and manual UI checks:
//
//   flutter run -t lib/main_dev.dart
//   flutter run -t lib/main_dev.dart --dart-define=SIGNED_IN=true
//   flutter run -t lib/main_dev.dart --dart-define=ONBOARDED=true
//
// Fake account:  demo@example.com / Demo1234
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/fake_auth_repository.dart';
import 'settings/app_settings.dart';
import 'theme/theme_controller.dart';

const bool _signedIn = bool.fromEnvironment('SIGNED_IN');
const bool _onboarded = bool.fromEnvironment('ONBOARDED');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  if (_onboarded || _signedIn) await prefs.setBool('onboarding_done', true);
  final auth = FakeAuthRepository(
    initialUser: _signedIn
        ? const AppUser(
            uid: 'fake-demo',
            email: 'demo@example.com',
            displayName: 'Demo User')
        : null,
  )..seed(name: 'Demo User', email: 'demo@example.com', password: 'Demo1234');

  runApp(ScaimApp(
    services: AppServices(
      auth: auth,
      theme: ThemeController(prefs),
      settings: AppSettings(prefs),
    ),
  ));
}
