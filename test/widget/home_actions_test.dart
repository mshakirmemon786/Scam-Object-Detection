import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:scaim_project/app/app.dart';
import 'package:scaim_project/features/gallery/gallery_result_page.dart';
import 'package:scaim_project/features/home/home_page.dart';

import '../helpers/services.dart';
import '../helpers/test_app.dart';

class _FakePicker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  _FakePicker(this.onPick);
  final Future<XFile?> Function() onPick;
  int calls = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    calls++;
    return onPick();
  }
}

Future<void> _home(WidgetTester t) async {
  await setDevice(t, Devices.normal);
  await t.pumpWidget(ScaimApp(
      services: await makeServices(auth: demoAuth(signedIn: true))));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('cancelling the gallery picker does nothing (no crash, no error)',
      (t) async {
    final picker = _FakePicker(() async => null);
    ImagePickerPlatform.instance = picker;
    await _home(t);
    await t.tap(find.text('Choose from gallery'));
    await t.pumpAndSettle();
    expect(picker.calls, 1);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(GalleryResultPage), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a picker failure shows a readable message', (t) async {
    ImagePickerPlatform.instance =
        _FakePicker(() async => throw Exception('picker crashed'));
    await _home(t);
    await t.tap(find.text('Choose from gallery'));
    await t.pumpAndSettle();
    expect(find.text('Could not open your gallery. Please try again.'),
        findsOneWidget);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('picking an image opens the result screen', (t) async {
    ImagePickerPlatform.instance =
        _FakePicker(() async => XFile('/nowhere/photo.jpg'));
    await _home(t);
    await t.tap(find.text('Choose from gallery'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(GalleryResultPage), findsOneWidget);
    expect(find.text('Result'), findsOneWidget);
    // the engine runs off-thread; do not wait for it here
    await t.pumpWidget(const SizedBox());
  });
}
