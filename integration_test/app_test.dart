// Runs ON THE EMULATOR/PHONE:
//   flutter test integration_test/app_test.dart -d <device>
// Needs: Firebase Auth emulator on the host (firebase_emulator/), the test
// images pushed to the app's files/test_images folder, camera permission
// granted (adb shell pm grant ... CAMERA).
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'dart:ui' show FrameTiming;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/features/auth/firebase_auth_repository.dart';
import 'package:scaim_project/features/camera/camera_page.dart';
import 'package:scaim_project/features/gallery/gallery_result_page.dart';

import '../test/helpers/auth_contract.dart';
import '../test/helpers/test_app.dart';

const _imgDir = '/data/data/com.example.scaim_project/files/test_images';

Future<void> _until(WidgetTester t, bool Function() ok,
    {Duration timeout = const Duration(seconds: 120)}) async {
  final end = DateTime.now().add(timeout);
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('timed out waiting');
    await t.pump(const Duration(milliseconds: 250));
  }
}

double _iou(Rect a, Rect b) {
  final i = a.intersect(b);
  if (i.width <= 0 || i.height <= 0) return 0;
  final inter = i.width * i.height;
  return inter / (a.width * a.height + b.width * b.height - inter);
}

/// Cat box the model gives on the upright original (checked by eye: it
/// covers the left cat).
const _leftCat = Rect.fromLTWH(0.02, 0.08, 0.46, 0.79);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // ------------------------------------------------------------------ auth
  group('Auth on the Firebase Auth Emulator (fake accounts, debug only)', () {
    setUpAll(() async {
      await Firebase.initializeApp();
      await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
    });
    var n = 0;
    authContract(
      create: () => FirebaseAuthRepository(),
      uniqueEmail: () =>
          'user${DateTime.now().microsecondsSinceEpoch}_${n++}@example.com',
    );
  });

  // --------------------------------------------------------------- gallery
  group('Gallery detection on device', () {
    Future<ResultBody?> open(WidgetTester t, String file) async {
      await t.pumpWidget(TestApp(home: GalleryResultPage(sourcePath: '$_imgDir/$file')));
      await _until(t, () =>
          find.byType(ResultBody).evaluate().isNotEmpty ||
          find.text('Could not read this image').evaluate().isNotEmpty);
      await t.pump(const Duration(milliseconds: 300));
      final f = find.byType(ResultBody);
      return f.evaluate().isEmpty ? null : t.widget<ResultBody>(f);
    }

    Detection? cat(ResultBody b) {
      final cats = b.result.detections.where((d) => d.label == 'cat').toList();
      return cats.isEmpty ? null : cats.first;
    }

    testWidgets('landscape: cat found and box sits on the cat', (t) async {
      final b = (await open(t, 'cats_landscape.jpg'))!;
      expect(cat(b), isNotNull);
      expect(_anyCatOnLeft(b, 0.5), isTrue, reason: "a cat box sits on the left cat");
      expect(b.image.width, 640);
      expect(b.image.height, 480);
    });

    for (final f in ['cats_exif6.jpg', 'cats_exif8.jpg', 'cats_exif3.jpg']) {
      testWidgets('rotated by EXIF ($f): shown upright, box on the cat',
          (t) async {
        final b = (await open(t, f))!;
        // upright landscape, as a person sees it
        expect(b.image.width, greaterThan(b.image.height), reason: 'upright');
        expect(cat(b), isNotNull, reason: 'cat should be found');
        expect(_anyCatOnLeft(b, 0.4), isTrue, reason: "a cat box sits on the cat");
      });
    }

    testWidgets('portrait photo: cat found, box inside the picture',
        (t) async {
      final b = (await open(t, 'cats_portrait_crop.jpg'))!;
      expect(b.image.height, greaterThan(b.image.width));
      final c = cat(b);
      expect(c, isNotNull);
      // left cat occupies most of this crop
      expect(_iou(c!.box, const Rect.fromLTWH(0.04, 0.08, 0.92, 0.79)),
          greaterThan(0.4));
    });

    testWidgets('very large image (6000x4500): works, shrunk, box on cat',
        (t) async {
      final sw = Stopwatch()..start();
      final b = (await open(t, 'cats_large.jpg'))!;
      debugPrint('LARGE_IMAGE_TOTAL_MS=${sw.elapsedMilliseconds}');
      expect(b.image.width, lessThanOrEqualTo(1600));
      expect(cat(b), isNotNull);
      expect(_anyCatOnLeft(b, 0.5), isTrue, reason: "a cat box sits on the left cat");
    });

    testWidgets('no-object image: NOTHING is found, clear message (strict)',
        (t) async {
      final b = (await open(t, 'no_object_gradient.jpg'))!;
      final dets = b.result.detections;
      debugPrint('NO_OBJECT_DETECTIONS=${dets.map((d) => "${d.label} ${(d.confidence * 100).round()}%").toList()}');
      expect(dets, isEmpty,
          reason: 'a smooth gradient must not give any detection');
      expect(find.text('Nothing found'), findsOneWidget);
    });

    testWidgets('two cats photo: 2 cats, no scissors, boxes on the cats',
        (t) async {
      final b = (await open(t, 'cats_landscape.jpg'))!;
      final dets = b.result.detections;
      debugPrint('TWO_CATS=${dets.map((d) => "${d.label} ${(d.confidence * 100).round()}%").toList()}');
      expect(dets.where((d) => d.label == 'cat').length, 2);
      expect(dets.where((d) => d.label == 'scissors'), isEmpty);
      expect(find.text('cat ×2'), findsOneWidget);
      final cats = dets.where((d) => d.label == 'cat').toList();
      expect(cats.any((c) => _iou(c.box, _leftCat) > 0.5), isTrue);
    });

    testWidgets('tiny 64x64 image does not crash', (t) async {
      final b = await open(t, 'tiny_64.jpg');
      expect(b, isNotNull);
    });

    testWidgets('noise image does not crash', (t) async {
      final b = await open(t, 'noise.jpg');
      expect(b, isNotNull);
    });

    testWidgets('corrupt file: error state with a way forward', (t) async {
      final b = await open(t, 'corrupt.jpg');
      expect(b, isNull);
      expect(find.text('Could not read this image'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Choose another image'), findsOneWidget);
    });

    testWidgets('missing file: error state, no crash', (t) async {
      final b = await open(t, 'does_not_exist.jpg');
      expect(b, isNull);
      expect(find.text('Could not read this image'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------- camera
  group('Camera on device', () {
    Finder ready() => find.byTooltip('Switch camera');

    Future<void> openCamera(WidgetTester t) async {
      await t.pumpWidget(TestApp(home: const CameraPage()));
      await _until(
          t, () => find.byTooltip('Back').evaluate().isNotEmpty &&
              (ready().evaluate().isNotEmpty ||
                  find.text('Camera problem').evaluate().isNotEmpty ||
                  find.text('Camera access is off').evaluate().isNotEmpty));
    }

    testWidgets('opens with permission granted: controls + sheet visible',
        (t) async {
      await openCamera(t);
      expect(find.text('Camera access is off'), findsNothing);
      expect(find.text('Camera problem'), findsNothing);
      expect(find.byTooltip('Turn flash on'), findsOneWidget);
      expect(ready(), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('flash toggles; switch to front hides flash; switch back',
        (t) async {
      await openCamera(t);
      await t.tap(find.byTooltip('Turn flash on'));
      await _until(
          t,
          () =>
              find.byTooltip('Turn flash off').evaluate().isNotEmpty ||
              find.textContaining('Flash is not available').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 30));
      final on = find.byTooltip('Turn flash off').evaluate().isNotEmpty;
      final unsupported =
          find.textContaining('Flash is not available').evaluate().isNotEmpty;
      debugPrint('FLASH on=$on unsupportedMessage=$unsupported');
      // Real phone: torch turns on. Emulator camera has no torch: the app
      // must say so instead of crashing.
      expect(on || unsupported, isTrue);
      if (on) {
        await t.tap(find.byTooltip('Turn flash off'));
        await t.pump(const Duration(seconds: 1));
        expect(find.byTooltip('Turn flash on'), findsOneWidget);
      }

      await t.tap(ready());
      await _until(t, () => find.byTooltip('Turn flash on').evaluate().isEmpty &&
          ready().evaluate().isNotEmpty, timeout: const Duration(seconds: 60));
      expect(find.text('Camera problem'), findsNothing);
      await t.tap(ready());
      await _until(t, () => find.byTooltip('Turn flash on').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 60));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('zoom, tap and camera switch do not crash', (t) async {
      final sem = t.ensureSemantics();
      await openCamera(t);
      final center = t.getCenter(find.byType(CameraPage));
      // tap on the preview (focus / identify)
      await t.tapAt(center);
      await t.pump(const Duration(seconds: 1));
      await t.tapAt(center + const Offset(60, 80));
      await t.pump(const Duration(seconds: 2));
      // zoom buttons (only those the camera supports are shown)
      final presets = find.bySemanticsLabel(RegExp(r'^Zoom \d'));
      debugPrint('ZOOM_PRESETS=${presets.evaluate().length}');
      for (final e in presets.evaluate().toList()) {
        await t.tap(find.byWidget(e.widget), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 600));
      }
      // two-finger pinch out and in
      final g1 = await t.startGesture(center - const Offset(20, 0));
      final g2 = await t.startGesture(center + const Offset(20, 0));
      for (var i = 1; i <= 8; i++) {
        await g1.moveTo(center - Offset(20.0 + i * 12, 0));
        await g2.moveTo(center + Offset(20.0 + i * 12, 0));
        await t.pump(const Duration(milliseconds: 50));
      }
      for (var i = 8; i >= 1; i--) {
        await g1.moveTo(center - Offset(20.0 + i * 12, 0));
        await g2.moveTo(center + Offset(20.0 + i * 12, 0));
        await t.pump(const Duration(milliseconds: 50));
      }
      await g1.up();
      await g2.up();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Camera problem'), findsNothing);
      // switch camera (back -> front -> back)
      await t.tap(ready());
      await _until(t, () => find.byTooltip('Turn flash on').evaluate().isEmpty && ready().evaluate().isNotEmpty, timeout: const Duration(seconds: 60));
      await t.tapAt(center);
      await t.pump(const Duration(seconds: 1));
      await t.tap(ready());
      await _until(t, () => find.byTooltip('Turn flash on').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 60));
      expect(find.text('Camera problem'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 500));
      sem.dispose();
    });

    testWidgets('open and close 10 times: no crash, memory stays bounded',
        (t) async {
      final rss = <int>[];
      for (var i = 1; i <= 10; i++) {
        await openCamera(t);
        expect(ready(), findsOneWidget, reason: 'cycle $i ready');
        await t.pump(const Duration(seconds: 2));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(milliseconds: 800));
        rss.add(ProcessInfo.currentRss ~/ (1024 * 1024));
        debugPrint('OPEN_CLOSE cycle=$i rssMB=${rss.last}');
      }
      final growth = rss.last - rss[2]; // from cycle 3 (warm) to cycle 10
      debugPrint('OPEN_CLOSE_RSS_MB=$rss growth_3_to_10=$growth');
      expect(growth, lessThan(150), reason: 'memory growth over 7 cycles');
    });

    testWidgets('5 minutes of continuous use: frames, memory, slow frames',
        (t) async {
      final slow = <int>[];
      int total = 0;
      void onTimings(List<FrameTiming> ts) {
        for (final f in ts) {
          total++;
          if (f.totalSpan.inMilliseconds > 100) slow.add(f.totalSpan.inMilliseconds);
        }
      }

      SchedulerBinding.instance.addTimingsCallback(onTimings);
      await openCamera(t);
      expect(ready(), findsOneWidget);
      final start = ProcessInfo.currentRss ~/ (1024 * 1024);
      final samples = <int>[start];
      for (var minute = 1; minute <= 5; minute++) {
        final end = DateTime.now().add(const Duration(minutes: 1));
        while (DateTime.now().isBefore(end)) {
          await t.pump(const Duration(milliseconds: 500));
        }
        samples.add(ProcessInfo.currentRss ~/ (1024 * 1024));
        debugPrint('FIVE_MIN minute=$minute rssMB=${samples.last} '
            'frames=$total slow(>100ms)=${slow.length}');
        expect(find.text('Camera problem'), findsNothing);
      }
      SchedulerBinding.instance.removeTimingsCallback(onTimings);
      debugPrint('FIVE_MIN_RSS_MB=$samples frames=$total '
          'slowFrames=${slow.length} worst=${slow.isEmpty ? 0 : slow.reduce((a, b) => a > b ? a : b)}ms');
      expect(samples.last - samples[1], lessThan(200),
          reason: 'memory growth after warm-up');
      await t.pumpWidget(const SizedBox());
    }, timeout: const Timeout(Duration(minutes: 9)));
  });
}

/// True if some "cat" box overlaps the left cat (the photo has two cats, so
/// "the first cat" can be either one).
bool _anyCatOnLeft(ResultBody b, double minIou) => b.result.detections
    .where((d) => d.label == 'cat')
    .any((d) => _iou(d.box, _leftCat) > minIou);
