import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/app/app.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/features/home/home_page.dart';
import 'package:scaim_project/features/settings/about_page.dart';
import 'package:scaim_project/features/settings/advanced_page.dart';
import 'package:scaim_project/features/settings/privacy_page.dart';
import 'package:scaim_project/features/settings/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/services.dart';
import '../helpers/test_app.dart';

Future<void> _home(WidgetTester t, {dynamic services}) async {
  await setDevice(t, Devices.normal);
  await t.pumpWidget(ScaimApp(
      services: services ?? await makeServices(auth: demoAuth(signedIn: true))));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('home shows both actions and no model names', (t) async {
    await _home(t);
    expect(find.text('Scan with camera'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
    for (final m in ['SSD', 'YOLO', 'MobileNet', 'PoseNet']) {
      expect(find.textContaining(m), findsNothing, reason: m);
    }
  });

  testWidgets('home -> settings -> back', (t) async {
    await _home(t);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Demo User'), findsOneWidget);
    expect(find.text('demo@example.com'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('settings: every row opens a page and back returns',
      (t) async {
    await _home(t);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();

    await t.tap(find.text('Advanced'));
    await t.pumpAndSettle();
    expect(find.byType(AdvancedPage), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.tap(find.text('Privacy policy'));
    await t.pumpAndSettle();
    expect(find.byType(PrivacyPage), findsOneWidget);
    expect(find.text('What stays on your phone'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.tap(find.text('About'));
    await t.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    await t.tap(find.text('Open-source licenses'));
    await t.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('advanced: model choice is saved and survives restart',
      (t) async {
    final services = await makeServices(auth: demoAuth(signedIn: true));
    await _home(t, services: services);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Advanced'));
    await t.pumpAndSettle();
    expect(services.settings.model, ModelKind.efficientdet);
    await t.tap(find.text('Fast mode (SSD MobileNet)'));
    await t.pumpAndSettle();
    expect(services.settings.model, ModelKind.ssd);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('detection_model'), 'ssd');
    // restart
    await t.pumpWidget(const SizedBox());
    final again = await makeServices(
        auth: demoAuth(signedIn: true), prefs: prefs);
    expect(again.settings.model, ModelKind.ssd);
  });

  testWidgets('advanced: speed switch is off by default, saved, threads 2/4',
      (t) async {
    final services = await makeServices(auth: demoAuth(signedIn: true));
    await _home(t, services: services);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Advanced'));
    await t.pumpAndSettle();
    expect(services.settings.showSpeed, isFalse);
    expect(services.settings.threads, 4);
    expect(services.settings.xnnpack, isTrue);
    await t.tap(find.text('Show detection speed'));
    await t.pumpAndSettle();
    expect(services.settings.showSpeed, isTrue);
    await t.tap(find.text('2'));
    await t.pumpAndSettle();
    expect(services.settings.threads, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('show_detection_speed'), isTrue);
    expect(prefs.getInt('detection_threads'), 2);
  });

  testWidgets('advanced lists all models with descriptions', (t) async {
    await _home(t);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Advanced'));
    await t.pumpAndSettle();
    for (final m in ModelKind.values) {
      expect(find.text(m.title), findsOneWidget);
    }
  });

  testWidgets('theme selector switches and persists', (t) async {
    final services = await makeServices(auth: demoAuth(signedIn: true));
    await _home(t, services: services);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    ThemeMode mode() => t.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(mode(), ThemeMode.system);
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(mode(), ThemeMode.dark);
    expect((await SharedPreferences.getInstance()).getString('theme_mode'),
        'dark');
    await t.tap(find.text('Light'));
    await t.pumpAndSettle();
    expect(mode(), ThemeMode.light);
    await t.tap(find.text('System'));
    await t.pumpAndSettle();
    expect(mode(), ThemeMode.system);
  });

  testWidgets('dark theme really changes the colors', (t) async {
    final services = await makeServices(auth: demoAuth(signedIn: true));
    await _home(t, services: services);
    final light = Theme.of(t.element(find.byType(HomePage))).colorScheme;
    await services.theme.setMode(ThemeMode.dark);
    await t.pumpAndSettle();
    final dark = Theme.of(t.element(find.byType(HomePage))).colorScheme;
    expect(light.primary, const Color(0xFF0B6B57));
    expect(dark.primary, const Color(0xFF5FD3B5));
    expect(light.surface == dark.surface, isFalse);
  });
}
