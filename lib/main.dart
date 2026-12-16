import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'core/widgets/state_views.dart';
import 'features/auth/firebase_auth_repository.dart';
import 'settings/app_settings.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

/// Debug-only: `--dart-define=AUTH_EMULATOR=true` points sign-in at the
/// Firebase Local Emulator Suite. Release builds can never do this.
const bool _useAuthEmulator = bool.fromEnvironment('AUTH_EMULATOR');
const String _emulatorHost =
    String.fromEnvironment('AUTH_EMULATOR_HOST', defaultValue: '10.0.2.2');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();

  try {
    await Firebase.initializeApp();
    if (kDebugMode && _useAuthEmulator) {
      await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    }
  } catch (e) {
    debugPrint('Firebase init failed: $e');
    runApp(const _StartupError());
    return;
  }

  runApp(ScaimApp(
    services: AppServices(
      auth: FirebaseAuthRepository(),
      theme: ThemeController(prefs),
      settings: AppSettings(prefs),
    ),
  ));
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: const Scaffold(
        body: ErrorState(
          title: 'Scaim could not start',
          message:
              'A required service failed to start. Please close the app and try again.',
          onAction: SystemNavigator.pop,
          actionLabel: 'Close app',
        ),
      ),
    );
  }
}
