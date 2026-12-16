import 'package:scaim_project/app/app_scope.dart';
import 'package:scaim_project/features/auth/auth_repository.dart';
import 'package:scaim_project/features/auth/fake_auth_repository.dart';
import 'package:scaim_project/settings/app_settings.dart';
import 'package:scaim_project/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Services backed by (mock) SharedPreferences, so tests can "restart" the
/// app by building new services over the same prefs.
Future<AppServices> makeServices({
  bool onboarded = true,
  FakeAuthRepository? auth,
  SharedPreferences? prefs,
}) async {
  if (prefs == null) {
    SharedPreferences.setMockInitialValues(
        {if (onboarded) 'onboarding_done': true});
    prefs = await SharedPreferences.getInstance();
  }
  return AppServices(
    auth: auth ?? FakeAuthRepository(latency: Duration.zero),
    theme: ThemeController(prefs),
    settings: AppSettings(prefs),
  );
}

FakeAuthRepository demoAuth({bool signedIn = false}) => FakeAuthRepository(
      latency: Duration.zero,
      initialUser: signedIn
          ? const AppUser(
              uid: 'u', email: 'demo@example.com', displayName: 'Demo User')
          : null,
    )..seed(name: 'Demo User', email: 'demo@example.com', password: 'Demo1234');
