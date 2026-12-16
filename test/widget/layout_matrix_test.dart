// Every screen on a small and a large phone, light and dark, normal and
// large system font. A layout overflow or build error fails the test.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/core/widgets/state_views.dart';
import 'package:scaim_project/features/auth/forgot_password_page.dart';
import 'package:scaim_project/features/auth/login_page.dart';
import 'package:scaim_project/features/auth/signup_page.dart';
import 'package:scaim_project/features/home/home_page.dart';
import 'package:scaim_project/features/onboarding/onboarding_page.dart';
import 'package:scaim_project/features/settings/about_page.dart';
import 'package:scaim_project/features/settings/advanced_page.dart';
import 'package:scaim_project/features/settings/privacy_page.dart';
import 'package:scaim_project/features/settings/settings_page.dart';

import '../helpers/services.dart';
import '../helpers/test_app.dart';

typedef Interact = Future<void> Function(WidgetTester t);

final _screens = <String, (Widget Function(), Interact?)>{
  'onboarding': (() => const OnboardingPage(), null),
  'login': (() => const LoginPage(), null),
  'login errors': (
    () => const LoginPage(),
    (t) async {
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
    }
  ),
  'signup': (() => const SignUpPage(), null),
  'signup errors': (
    () => const SignUpPage(),
    (t) async {
      await t.tap(find.widgetWithText(FilledButton, 'Create account'));
      await t.pumpAndSettle();
    }
  ),
  'forgot password': (() => const ForgotPasswordPage(), null),
  'home': (() => const HomePage(), null),
  'settings': (() => const SettingsPage(), null),
  'advanced': (() => const AdvancedPage(), null),
  'privacy': (() => const PrivacyPage(), null),
  'about': (() => const AboutPage(), null),
  'permission denied': (
    () => const Scaffold(
          body: PermissionDeniedState(
            title: 'Camera access is off',
            message:
                'Scaim needs the camera to find objects live. Your video never leaves your phone.',
            permanentlyDenied: true,
            onRequest: _noop,
            onOpenSettings: _noop,
          ),
        ),
    null
  ),
  'error state': (
    () => const Scaffold(
          body: ErrorState(
              title: 'Camera problem',
              message: 'The camera could not be started (CameraAccessDenied).',
              onAction: _noop,
              secondaryLabel: 'Go back',
              onSecondary: _noop),
        ),
    null
  ),
  'empty state': (
    () => const Scaffold(
          body: EmptyState(
              title: 'Nothing found',
              message:
                  'Scaim looks for 80 everyday things like people, pets, vehicles, furniture and food. Try a clearer photo or a different angle.'),
        ),
    null
  ),
};

void _noop() {}

void main() {
  setUpAll(loadAppFonts);

  final devices = {'small 360x640': Devices.small, 'large 430x932': Devices.large};
  final scales = [1.0, 1.6, 2.0];

  _screens.forEach((name, spec) {
    for (final d in devices.entries) {
      for (final b in Brightness.values) {
        for (final s in scales) {
          testWidgets('$name | ${d.key} | ${b.name} | font x$s', (t) async {
            await setDevice(t, d.value, textScale: s, brightness: b);
            await t.pumpWidget(TestApp(
                home: spec.$1(), auth: demoAuth(signedIn: true)));
            await t.pumpAndSettle();
            await spec.$2?.call(t);
            expect(t.takeException(), isNull,
                reason: 'layout/build error on $name');
          });
        }
      }
    }
  });
}
