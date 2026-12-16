// ignore_for_file: prefer_const_constructors
@Tags(['screenshots'])
library;

// Generates docs/screenshots/after/*.png with the REAL fonts, for every
// screen in light and dark mode:
//   flutter test --update-goldens test/screenshots
// These are widget-test renders (not emulator captures).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:scaim_project/core/widgets/app_button.dart';
import 'package:scaim_project/core/widgets/app_card.dart';
import 'package:scaim_project/core/widgets/app_text_field.dart';
import 'package:scaim_project/core/widgets/skeleton.dart';
import 'package:scaim_project/core/widgets/state_views.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/tflite_engine.dart';
import 'package:scaim_project/features/auth/auth_repository.dart';
import 'package:scaim_project/features/auth/fake_auth_repository.dart';
import 'package:scaim_project/features/auth/forgot_password_page.dart';
import 'package:scaim_project/features/auth/login_page.dart';
import 'package:scaim_project/features/auth/signup_page.dart';
import 'package:scaim_project/features/gallery/gallery_result_page.dart';
import 'package:scaim_project/features/home/home_page.dart';
import 'package:scaim_project/features/onboarding/onboarding_page.dart';
import 'package:scaim_project/features/settings/about_page.dart';
import 'package:scaim_project/features/settings/advanced_page.dart';
import 'package:scaim_project/features/settings/privacy_page.dart';
import 'package:scaim_project/features/settings/settings_page.dart';

import '../helpers/test_app.dart';

const _out = '../../docs/screenshots/after/ui';

AppUser _demo() => const AppUser(
    uid: 'u', email: 'demo@example.com', displayName: 'Demo User');

FakeAuthRepository _auth() => FakeAuthRepository(
      latency: Duration.zero,
      initialUser: _demo(),
    )..seed(name: 'Demo User', email: 'demo@example.com', password: 'Demo1234');

Future<void> _shot(WidgetTester t, String name) async {
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile('$_out/${name.replaceAll('/', '_')}.png'));
}

/// Registers one test per brightness.
void screen(
  String name,
  Widget Function() home, {
  Future<void> Function(WidgetTester t)? interact,
  FakeAuthRepository Function()? auth,
  bool settle = true,
}) {
  for (final b in [Brightness.light, Brightness.dark]) {
    testWidgets('$name ${b.name}', (t) async {
      await setDevice(t, Devices.normal, brightness: b);
      await t.pumpWidget(TestApp(home: home(), auth: auth?.call() ?? _auth()));
      if (settle) {
        await t.pumpAndSettle();
      } else {
        await t.pump(const Duration(milliseconds: 600));
      }
      if (interact != null) await interact(t);
      await _shot(t, '${name}_${b.name}');
    });
  }
}

late PreparedImage _photo;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    // A synthetic photo-like picture (layout demo only).
    final im = img.Image(width: 640, height: 480);
    for (var y = 0; y < 480; y++) {
      for (var x = 0; x < 640; x++) {
        im.setPixelRgb(x, y, 120 + y ~/ 8, 150 - x ~/ 12, 170 + x ~/ 16);
      }
    }
    img.fillRect(im,
        x1: 60, y1: 200, x2: 280, y2: 420, color: img.ColorRgb8(70, 110, 90));
    img.fillRect(im,
        x1: 340, y1: 120, x2: 560, y2: 360, color: img.ColorRgb8(150, 90, 70));
    final f = File('${fixtureDir().path}/photo.png')
      ..writeAsBytesSync(img.encodePng(im));
    _photo = PreparedImage(f.path, 640, 480);
  });

  // 1. Onboarding
  screen('01_onboarding_1', () => const OnboardingPage());
  screen('02_onboarding_2', () => const OnboardingPage(),
      interact: (t) async {
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
  });
  screen('03_onboarding_3', () => const OnboardingPage(), interact: (t) async {
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
  });

  // 2. Auth
  screen('04_login', () => const LoginPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero));
  screen('05_login_errors', () => const LoginPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero),
      interact: (t) async {
    await t.tap(find.text('Log in'));
    await t.pumpAndSettle();
  });
  screen('06_login_wrong_password', () => const LoginPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero)
        ..seed(name: 'Demo', email: 'demo@example.com', password: 'Demo1234'),
      interact: (t) async {
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'demo@example.com');
    await t.enterText(fields.at(1), 'wrongpass1');
    await t.tap(find.text('Log in'));
    await t.pumpAndSettle();
  });
  screen('07_signup', () => const SignUpPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero));
  screen('08_signup_errors', () => const SignUpPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero),
      interact: (t) async {
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(1), 'not-an-email');
    await t.enterText(fields.at(2), 'short');
    await t.tap(find.text('Create account'));
    await t.pumpAndSettle();
  });
  screen('09_forgot_password', () => const ForgotPasswordPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero));
  screen('10_forgot_password_sent', () => const ForgotPasswordPage(),
      auth: () => FakeAuthRepository(latency: Duration.zero),
      interact: (t) async {
    await t.enterText(find.byType(TextFormField), 'demo@example.com');
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
  });

  // 3. Main
  screen('11_home', () => const HomePage());
  screen('12_settings', () => const SettingsPage());
  screen('13_settings_reauth', () => const SettingsPage(),
      auth: () => _auth()..recentLogin = false, interact: (t) async {
    await t.tap(find.text('Delete account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
  });
  screen('14_advanced', () => const AdvancedPage());
  screen('15_privacy', () => const PrivacyPage());
  screen('16_about', () => const AboutPage());

  // 4. Gallery result states
  screen('17_gallery_result', () => _Result(result: _sample()),
      interact: _loadPhoto);
  screen('18_gallery_nothing_found',
      () => _Result(result: FrameResult.empty),
      interact: _loadPhoto);
  screen('19_gallery_loading', () => const _Frame(child: ResultSkeleton()),
      settle: false);
  screen(
      '20_gallery_error',
      () => const _Frame(
              child: ErrorState(
            title: 'Could not read this image',
            message:
                'The photo could not be opened or analysed. Try a different image.',
            onAction: _noop,
            secondaryLabel: 'Choose another image',
            onSecondary: _noop,
          )));

  // 5. Camera states (the live preview itself is shown by emulator shots)
  screen(
      '21_camera_permission_denied',
      () => const _Frame(
          title: 'Camera',
          child: PermissionDeniedState(
        title: 'Camera access is off',
        message:
            'Scaim needs the camera to find objects live. Your video never leaves your phone.',
        permanentlyDenied: true,
        onRequest: _noop,
        onOpenSettings: _noop,
      )));
  screen('22_camera_loading',
      () => const _Frame(title: 'Camera', child: LoadingState(message: 'Preparing…')),
      settle: false);

  // 6. Design system sheet
  screen('23_components', () => const _Components(), settle: false);
}

void _noop() {}

Future<void> _loadPhoto(WidgetTester t) async {
  // Let the real image decoder run (it needs real async time in tests).
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await t.pump();
}

FrameResult _sample() => const FrameResult(detections: [
      Detection('cat', 0.87, Rect.fromLTWH(0.52, 0.22, 0.38, 0.5)),
      Detection('couch', 0.64, Rect.fromLTWH(0.08, 0.38, 0.38, 0.5)),
      Detection('remote', 0.41, Rect.fromLTWH(0.12, 0.12, 0.18, 0.1)),
    ]);

class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.title = 'Result'});
  final Widget child;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(child: child),
      );
}

class _Result extends StatelessWidget {
  const _Result({required this.result});
  final FrameResult result;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Result'),
          actions: [
            IconButton(
                onPressed: () {}, icon: const Icon(Icons.ios_share_rounded))
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ResultBody(
                  image: _photo,
                  result: result,
                  selected: result.detections.isEmpty ? null : 0,
                  onSelect: (_) {},
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: AppButton(
                  label: 'Try another image',
                  icon: Icons.photo_library_rounded,
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
      );
}

class _Components extends StatelessWidget {
  const _Components();

  @override
  Widget build(BuildContext context) {
    final ctrl = TextEditingController();
    return Scaffold(
      appBar: AppBar(title: const Text('Design system')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppButton(label: 'Primary', onPressed: () {}),
          const SizedBox(height: 8),
          AppButton.tonal(label: 'Tonal', onPressed: () {}),
          const SizedBox(height: 8),
          AppButton.outlined(label: 'Outlined', onPressed: () {}),
          const SizedBox(height: 8),
          AppButton(label: 'Loading', loading: true, onPressed: () {}),
          const SizedBox(height: 8),
          const AppButton(label: 'Disabled', onPressed: null),
          const SizedBox(height: 16),
          AppTextField(controller: ctrl, label: 'Email', icon: Icons.mail_outline_rounded),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Card'),
                SizedBox(height: 12),
                SkeletonRow(),
                SkeletonRow(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
