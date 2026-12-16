import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/app/app_scope.dart';
import 'package:scaim_project/features/auth/fake_auth_repository.dart';
import 'package:scaim_project/settings/app_settings.dart';
import 'package:scaim_project/theme/app_theme.dart';
import 'package:scaim_project/theme/theme_controller.dart';

/// Loads the real app fonts so screenshots look like the device.
Future<void> loadAppFonts() async {
  final manrope = FontLoader('Manrope')
    ..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
  await manrope.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

/// Screen sizes in logical pixels.
class Devices {
  static const small = Size(360, 640); // small phone
  static const normal = Size(411, 891); // typical phone
  static const large = Size(430, 932); // large phone
}

Future<void> setDevice(
  WidgetTester tester,
  Size logical, {
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  const dpr = 2.625;
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = Size(logical.width * dpr, logical.height * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
  });
}

class TestApp extends StatelessWidget {
  TestApp({
    super.key,
    required this.home,
    FakeAuthRepository? auth,
    this.themeMode = ThemeMode.system,
  }) : auth = auth ?? FakeAuthRepository(latency: Duration.zero);

  final Widget home;
  final FakeAuthRepository auth;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: AppServices(
        auth: auth,
        theme: ThemeController(null),
        settings: AppSettings(null),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: home,
      ),
    );
  }
}

/// Fixtures dir (temp) for generated images.
Directory fixtureDir() {
  final d = Directory('${Directory.systemTemp.path}/scaim_test_fixtures');
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}
