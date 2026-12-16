import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/app/app.dart';
import 'package:scaim_project/features/auth/fake_auth_repository.dart';
import 'package:scaim_project/features/auth/forgot_password_page.dart';
import 'package:scaim_project/features/auth/login_page.dart';
import 'package:scaim_project/features/auth/signup_page.dart';
import 'package:scaim_project/features/home/home_page.dart';
import 'package:scaim_project/features/onboarding/onboarding_page.dart';
import 'package:scaim_project/features/settings/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/services.dart';
import '../helpers/test_app.dart';

Finder _field(int i) => find.byType(TextFormField).at(i);

Future<void> _launch(WidgetTester t, FakeAuthRepository auth,
    {bool onboarded = true, SharedPreferences? prefs}) async {
  await setDevice(t, Devices.normal);
  final services =
      await makeServices(onboarded: onboarded, auth: auth, prefs: prefs);
  await t.pumpWidget(ScaimApp(services: services));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('onboarding', () {
    testWidgets('shows once: first launch -> onboarding, skip -> login',
        (t) async {
      final auth = demoAuth();
      await _launch(t, auth, onboarded: false);
      expect(find.byType(OnboardingPage), findsOneWidget);
      expect(find.text('Point. Scan. Know.'), findsOneWidget);
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('three pages then Get started', (t) async {
      await _launch(t, demoAuth(), onboarded: false);
      await t.tap(find.text('Next'));
      await t.pumpAndSettle();
      expect(find.text('Pick any photo'), findsOneWidget);
      await t.tap(find.text('Next'));
      await t.pumpAndSettle();
      expect(find.text('Private by design'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget); // hidden (opacity 0)
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('not shown again after restart', (t) async {
      final auth = demoAuth();
      await _launch(t, auth, onboarded: false);
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      // "restart": brand-new widget tree over the same stored prefs
      await t.pumpWidget(const SizedBox());
      await _launch(t, auth, prefs: prefs);
      expect(find.byType(OnboardingPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
    });
  });

  group('login', () {
    testWidgets('empty fields show inline errors', (t) async {
      await _launch(t, demoAuth());
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
    });

    testWidgets('invalid email is explained', (t) async {
      await _launch(t, demoAuth());
      await t.enterText(_field(0), 'not-an-email');
      await t.enterText(_field(1), 'whatever1');
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.textContaining('valid email'), findsOneWidget);
    });

    testWidgets('wrong password shows a readable error and stays on login',
        (t) async {
      await _launch(t, demoAuth());
      await t.enterText(_field(0), 'demo@example.com');
      await t.enterText(_field(1), 'WrongPass1');
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.text('Incorrect email or password.'), findsOneWidget);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('correct login opens home with the user name', (t) async {
      await _launch(t, demoAuth());
      await t.enterText(_field(0), 'demo@example.com');
      await t.enterText(_field(1), 'Demo1234');
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Hi, Demo'), findsOneWidget);
    });

    testWidgets('no internet shows a clear message', (t) async {
      final auth = demoAuth()..offline = true;
      await _launch(t, auth);
      await t.enterText(_field(0), 'demo@example.com');
      await t.enterText(_field(1), 'Demo1234');
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('show/hide password toggles the field', (t) async {
      await _launch(t, demoAuth());
      EditableText editable() => t.widget<EditableText>(
          find.descendant(of: _field(1), matching: find.byType(EditableText)));
      expect(editable().obscureText, isTrue);
      await t.tap(find.byTooltip('Show password'));
      await t.pump();
      expect(editable().obscureText, isFalse);
      await t.tap(find.byTooltip('Hide password'));
      await t.pump();
      expect(editable().obscureText, isTrue);
    });

    testWidgets('Google button signs in', (t) async {
      await _launch(t, demoAuth());
      await t.tap(find.text('Continue with Google'));
      await t.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('login button shows a loading state while waiting',
        (t) async {
      final auth = FakeAuthRepository(latency: const Duration(seconds: 1))
        ..seed(name: 'Demo', email: 'demo@example.com', password: 'Demo1234');
      await _launch(t, auth);
      await t.enterText(_field(0), 'demo@example.com');
      await t.enterText(_field(1), 'Demo1234');
      await t.tap(find.text('Log in'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  group('sign up', () {
    Future<void> toSignUp(WidgetTester t) async {
      await t.tap(find.text('Create account'));
      await t.pumpAndSettle();
      expect(find.byType(SignUpPage), findsOneWidget);
    }

    testWidgets('validation: empty, bad email, weak and mismatching password',
        (t) async {
      await _launch(t, demoAuth());
      await toSignUp(t);
      await t.tap(find.widgetWithText(FilledButton, 'Create account'));
      await t.pumpAndSettle();
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Create a password.'), findsOneWidget);
      expect(find.text('Repeat your password.'), findsOneWidget);

      await t.enterText(_field(0), 'Ayesha');
      await t.enterText(_field(1), 'bad');
      await t.enterText(_field(2), 'short');
      await t.enterText(_field(3), 'different');
      await t.tap(find.widgetWithText(FilledButton, 'Create account'));
      await t.pumpAndSettle();
      expect(find.textContaining('valid email'), findsOneWidget);
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(find.text('Passwords do not match.'), findsOneWidget);
    });

    testWidgets('existing email shows an error', (t) async {
      await _launch(t, demoAuth());
      await toSignUp(t);
      await t.enterText(_field(0), 'Someone');
      await t.enterText(_field(1), 'demo@example.com');
      await t.enterText(_field(2), 'Secret123');
      await t.enterText(_field(3), 'Secret123');
      await t.tap(find.widgetWithText(FilledButton, 'Create account'));
      await t.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(find.byType(SignUpPage), findsOneWidget);
    });

    testWidgets('success opens home and clears the back stack', (t) async {
      await _launch(t, demoAuth());
      await toSignUp(t);
      await t.enterText(_field(0), 'Ayesha Khan');
      await t.enterText(_field(1), 'ayesha@example.com');
      await t.enterText(_field(2), 'Secret123');
      await t.enterText(_field(3), 'Secret123');
      await t.tap(find.widgetWithText(FilledButton, 'Create account'));
      await t.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Hi, Ayesha'), findsOneWidget);
      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('"Log in" link goes back to login', (t) async {
      await _launch(t, demoAuth());
      await toSignUp(t);
      await t.tap(find.text('Log in'));
      await t.pumpAndSettle();
      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
    });
  });

  group('forgot password', () {
    Future<void> open(WidgetTester t) async {
      await t.tap(find.text('Forgot password?'));
      await t.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
    }

    testWidgets('invalid email is rejected', (t) async {
      await _launch(t, demoAuth());
      await open(t);
      await t.enterText(find.byType(TextFormField), 'nope');
      await t.tap(find.text('Send reset link'));
      await t.pumpAndSettle();
      expect(find.textContaining('valid email'), findsOneWidget);
    });

    testWidgets('success shows confirmation and records the request',
        (t) async {
      final auth = demoAuth();
      await _launch(t, auth);
      await open(t);
      await t.enterText(find.byType(TextFormField), 'demo@example.com');
      await t.tap(find.text('Send reset link'));
      await t.pumpAndSettle();
      expect(find.text('Check your email'), findsOneWidget);
      expect(auth.resetRequests, ['demo@example.com']);
      await t.tap(find.text('Back to log in'));
      await t.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('email typed on login is carried over', (t) async {
      await _launch(t, demoAuth());
      await t.enterText(_field(0), 'demo@example.com');
      await open(t);
      expect(find.text('demo@example.com'), findsOneWidget);
    });

    testWidgets('no internet shows a message', (t) async {
      final auth = demoAuth()..offline = true;
      await _launch(t, auth);
      await open(t);
      await t.enterText(find.byType(TextFormField), 'demo@example.com');
      await t.tap(find.text('Send reset link'));
      await t.pumpAndSettle();
      expect(find.textContaining('No internet connection'), findsOneWidget);
    });
  });

  group('session', () {
    testWidgets('restart while logged in goes straight to home', (t) async {
      await _launch(t, demoAuth(signedIn: true));
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('log out from settings returns to login with no back stack',
        (t) async {
      await _launch(t, demoAuth(signedIn: true));
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Log out'));
      await t.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SettingsPage), findsNothing);
      expect(find.byType(HomePage), findsNothing);
    });

    testWidgets('cancelling the log out dialog keeps the session', (t) async {
      await _launch(t, demoAuth(signedIn: true));
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
    });

    testWidgets('delete account (recent login) -> login screen', (t) async {
      final auth = demoAuth(signedIn: true);
      await _launch(t, auth);
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete account'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Delete'));
      await t.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(auth.currentUser, isNull);
    });

    testWidgets('delete account asks for the password when login is old',
        (t) async {
      final auth = demoAuth(signedIn: true);
      // signIn first so the fake knows the current email
      await t.runAsync(() =>
          auth.signIn(email: 'demo@example.com', password: 'Demo1234'));
      auth.recentLogin = false;
      await _launch(t, auth);
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete account'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Delete'));
      await t.pumpAndSettle();
      expect(find.text('Confirm it is you'), findsOneWidget);

      await t.enterText(find.widgetWithText(TextFormField, 'Password'), 'bad');
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(find.text('Incorrect email or password.'), findsOneWidget);

      await t.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'Demo1234');
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(auth.currentUser, isNull);
    });
  });
}
