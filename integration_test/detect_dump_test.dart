// Runs the REAL app engine (same code path as the gallery screen) on every image in
// the app's files/test_images folder and writes the results as JSON next to it.
//   flutter test integration_test/detect_dump_test.dart -d <device> --dart-define=TAG=baseline
// Pull with:  adb exec-out run-as com.example.scaim_project cat files/dump_<TAG>_<MODEL>.json
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/tflite_engine.dart';

const _dir = '/data/data/com.example.scaim_project/files/test_images';
const _tag = String.fromEnvironment('TAG', defaultValue: 'run');
const _model = String.fromEnvironment('MODEL', defaultValue: 'ssd');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('dump detections for test_images', (t) async {
    await t.runAsync(() async {
      final files = Directory(_dir)
          .listSync()
          .whereType<File>()
          .where((f) =>
              RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(f.path))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      final tmp = await getTemporaryDirectory();
      final det = Detector();
      await det.load(
          switch (_model) {
            'yolo' => ModelKind.yolo,
            'efficientdet' => ModelKind.efficientdet,
            _ => ModelKind.ssd,
          },
          threads: const int.fromEnvironment('THREADS', defaultValue: 4),
          xnnpack: const bool.fromEnvironment('XNN', defaultValue: true));
      final out = <String, Object?>{};
      for (final f in files) {
        final name = f.path.split('/').last;
        final sw = Stopwatch()..start();
        PreparedImage prepared;
        int prepMs;
        FrameResult r;
        try {
          prepared = await TfliteEngine.prepareImage(f.path, tmp.path);
          prepMs = sw.elapsedMilliseconds;
          r = await det.runImage(prepared.path);
        } catch (e) {
          out[name] = {'error': e.toString().split('\n').first};
          continue;
        }
        out[name] = {
          'prep_ms': prepMs,
          'infer_ms': r.inferMs,
          'ms': sw.elapsedMilliseconds,
          'size': [prepared.width, prepared.height],
          'dets': [
            for (final d in r.detections)
              [
                d.label,
                d.confidence,
                d.box.left,
                d.box.top,
                d.box.right,
                d.box.bottom
              ]
          ],
        };
      }
      det.close();
      final docs = await getApplicationSupportDirectory(); // .../files
      for (final e in out.entries) {
        // ignore: avoid_print
        print('DUMP ${jsonEncode({e.key: e.value})}');
      }
      File('${docs.path}/dump_${_tag}_$_model.json')
          .writeAsStringSync(jsonEncode(out));
      // ignore: avoid_print
      print('DUMP_DONE ${files.length} images -> ${docs.path}');
    });
  }, timeout: const Timeout(Duration(minutes: 30)));
}
