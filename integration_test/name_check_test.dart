// Runs the REAL engine with the MobileNet name check on a device.
//   files/parity/*.png      224x224 images: raw MobileNet output (compare with
//                           tool/eval/name_ref.py, same pixels on both sides)
//   files/test_images/*.jpg gallery path (detector + name check), plus one
//                           simulated camera tap in the middle of new_* photos
// Lines start with "DUMP " (JSON).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/tflite_engine.dart';

const _root = '/data/data/com.example.scaim_project/files';

void dump(Map<String, Object?> m) {
  // ignore: avoid_print
  print('DUMP ${jsonEncode(m)}');
}

List<File> filesIn(String dir) => Directory(dir)
    .listSync()
    .whereType<File>()
    .toList()
  ..sort((a, b) => a.path.compareTo(b.path));

/// The photo as a YUV420 frame, so the camera code path can be exercised.
FrameData frameOf(img.Image im) {
  final w = im.width & ~1, h = im.height & ~1;
  final y = Uint8List(w * h);
  final u = Uint8List(w * h ~/ 4), v = Uint8List(w * h ~/ 4);
  for (var j = 0; j < h; j++) {
    for (var i = 0; i < w; i++) {
      final p = im.getPixel(i, j);
      final r = p.r.toDouble(), g = p.g.toDouble(), b = p.b.toDouble();
      y[j * w + i] = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
      if (i.isEven && j.isEven) {
        final k = (j >> 1) * (w >> 1) + (i >> 1);
        u[k] = (128 - 0.168736 * r - 0.331264 * g + 0.5 * b).round().clamp(0, 255);
        v[k] = (128 + 0.5 * r - 0.418688 * g - 0.081312 * b).round().clamp(0, 255);
      }
    }
  }
  return FrameData(
      width: w,
      height: h,
      planes: [y, u, v],
      rowStrides: [w, w >> 1, w >> 1],
      uvPixelStride: 1);
}

Future<Uint8List> bytesOf(String asset) async {
  final d = await rootBundle.load(asset);
  return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
}

Future<List<String>> linesOf(String asset) async =>
    LineSplitter.split(await rootBundle.loadString(asset))
        .map((e) => e.trim())
        .toList();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('name check on a device', (t) async {
    await t.runAsync(() async {
      const cam = 'assets/camera';
      final labels = await linesOf('$cam/mobilenet_v1_1.0_224.txt');
      final namer = TfliteEngine()
        ..loadModelBytes(
            await bytesOf('$cam/mobilenet_v1_1.0_224.tflite'), labels);
      for (final f in filesIn('$_root/parity')) {
        final p = (await namer.classifyImageRegions(f.path, [
          [0, 0, 1, 1]
        ]))
            .first;
        final order = List<int>.generate(p.length, (i) => i)
          ..sort((a, b) => p[b].compareTo(p[a]));
        dump({
          'parity': f.path.split('/').last,
          'top': [for (final i in order.take(3)) [labels[i], p[i]]],
        });
      }
      namer.close();

      final tmp = await getTemporaryDirectory();
      final gallery = Detector();
      await gallery.load(ModelKind.efficientdet);
      final core = DetectorCore()
        ..load(
            ModelKind.efficientdet,
            await bytesOf(ModelKind.efficientdet.modelAsset),
            await linesOf(ModelKind.efficientdet.labelsAsset))
        ..loadNamer(
            await bytesOf('$cam/mobilenet_v1_1.0_224.tflite'), labels);
      for (final f in filesIn('$_root/test_images')) {
        final name = f.path.split('/').last;
        final prepared = await TfliteEngine.prepareImage(f.path, tmp.path);
        final r = await gallery.runImage(prepared.path);
        dump({
          'image': name,
          'size': [prepared.width, prepared.height],
          'nameMs': r.nameMs,
          'dets': [
            for (final d in r.detections)
              [d.label, d.confidence, d.box.left, d.box.top, d.box.right, d.box.bottom]
          ],
        });
        if (!name.startsWith('new_')) continue;
        final frame =
            frameOf(img.decodeImage(File(prepared.path).readAsBytesSync())!);
        final tap = core.identify(frame,
            rotation: 0,
            mirror: false,
            crop: [0.1, 0.1, 0.8, 0.8],
            point: const Offset(0.5, 0.5));
        dump({
          'tap': name,
          'nameMs': tap.nameMs,
          'dets': [for (final d in tap.detections) [d.label, d.confidence]],
        });
      }
      gallery.close();
      core.close();
    });
  }, timeout: const Timeout(Duration(minutes: 15)));
}
