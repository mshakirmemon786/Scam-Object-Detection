import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';

import 'package:flutter/services.dart';

import 'tflite_engine.dart';

/// The models bundled with the app. Only [ssd] and [yolo] produce boxes;
/// [mobilenet] and [posenet] are exposed under Settings > Advanced.
enum ModelKind { ssd, yolo, mobilenet, posenet }

extension ModelKindInfo on ModelKind {
  String get title => switch (this) {
        ModelKind.ssd => 'SSD MobileNet',
        ModelKind.yolo => 'Tiny YOLOv2',
        ModelKind.mobilenet => 'MobileNet (classifier)',
        ModelKind.posenet => 'PoseNet (body points)',
      };

  String get description => switch (this) {
        ModelKind.ssd => 'Fast, balanced. 80 everyday object types.',
        ModelKind.yolo => 'Slower, larger. 80 everyday object types.',
        ModelKind.mobilenet =>
          'Names what the whole camera view looks like. No boxes.',
        ModelKind.posenet => 'Shows body joints for one person. No boxes.',
      };

  String get modelAsset => switch (this) {
        ModelKind.ssd => 'assets/camera/ssd_mobilenet.tflite',
        ModelKind.yolo => 'assets/camera/yolov2_tiny.tflite',
        ModelKind.mobilenet => 'assets/camera/mobilenet_v1_1.0_224.tflite',
        ModelKind.posenet =>
          'assets/camera/posenet_mv1_075_float_from_checkpoints.tflite',
      };

  String? get labelsAsset => switch (this) {
        ModelKind.ssd => 'assets/camera/ssd_mobilenet.txt',
        ModelKind.yolo => 'assets/camera/yolov2_tiny.txt',
        ModelKind.mobilenet => 'assets/camera/mobilenet_v1_1.0_224.txt',
        ModelKind.posenet => null,
      };

  /// Produces boxes (usable on a gallery image too).
  bool get isDetector => this == ModelKind.ssd || this == ModelKind.yolo;
}

/// One detected object. [box] is normalised (0..1) in the upright image.
class Detection {
  const Detection(this.label, this.confidence, this.box);
  final String label;
  final double confidence;
  final Rect box;
}

class Classification {
  const Classification(this.label, this.confidence);
  final String label;
  final double confidence;
}

class PoseKeypoint {
  const PoseKeypoint(this.part, this.point, this.score);
  final String part;
  final Offset point; // normalised
  final double score;
}

/// Everything one inference pass can return.
class FrameResult {
  const FrameResult({
    this.detections = const [],
    this.classifications = const [],
    this.keypoints = const [],
  });

  final List<Detection> detections;
  final List<Classification> classifications;
  final List<PoseKeypoint> keypoints;

  bool get isEmpty =>
      detections.isEmpty && classifications.isEmpty && keypoints.isEmpty;

  static const empty = FrameResult();
}

/// The synchronous detection logic. It runs inside the worker isolate (see
/// [Detector]); thresholds are the ones the original app used (tuning them is
/// a separate task).
class DetectorCore {
  final TfliteEngine _engine = TfliteEngine();
  ModelKind? _kind;

  bool get isReady => _engine.isLoaded && _kind != null;

  void load(ModelKind kind, Uint8List modelBytes, List<String> labels) {
    _kind = null;
    _engine.loadModelBytes(modelBytes, labels, name: kind.modelAsset);
    _kind = kind;
  }

  FrameResult runFrame(FrameData frame,
      {required int rotation, required bool mirror}) {
    final kind = _kind;
    if (kind == null || !_engine.isLoaded) return FrameResult.empty;
    _engine.frameRotation = rotation;
    _engine.frameMirror = mirror;
    switch (kind) {
      case ModelKind.ssd:
        return FrameResult(
            detections: _toDetections(_engine.ssdOnFrame(frame,
                threshold: 0.4, numResultsPerClass: 1)));
      case ModelKind.yolo:
        return FrameResult(
            detections: _toDetections(_engine.yoloOnFrame(frame,
                threshold: 0.2, numResultsPerClass: 1)));
      case ModelKind.mobilenet:
        return FrameResult(
            classifications: _engine
                .classifyFrame(frame, numResults: 2)
                .map((m) => Classification(
                    m['label'] as String, (m['confidence'] as num).toDouble()))
                .toList());
      case ModelKind.posenet:
        final poses = _engine.poseOnFrame(frame);
        if (poses.isEmpty) return FrameResult.empty;
        final kps = (poses.first['keypoints'] as Map).values.map((k) {
          final m = k as Map;
          return PoseKeypoint(
            m['part'] as String,
            Offset((m['x'] as num).toDouble(), (m['y'] as num).toDouble()),
            (m['score'] as num).toDouble(),
          );
        }).toList();
        return FrameResult(keypoints: kps);
    }
  }

  /// Detects objects in an upright image file (see
  /// [TfliteEngine.prepareImage]). Only valid for box models.
  Future<FrameResult> runImage(String path) async {
    final kind = _kind;
    if (kind == null || !_engine.isLoaded) {
      throw StateError('Model is not loaded');
    }
    if (kind == ModelKind.yolo) {
      return FrameResult(
          detections: _toDetections(await _engine.yoloOnImage(path,
              threshold: 0.3, numResultsPerClass: 1)));
    }
    return FrameResult(
        detections: _toDetections(
            await _engine.ssdOnImage(path, numResultsPerClass: 1)));
  }

  static List<Detection> _toDetections(List<Map<String, dynamic>> raw) {
    final list = raw.map((m) {
      final r = m['rect'] as Map;
      final x = (r['x'] as num).toDouble();
      final y = (r['y'] as num).toDouble();
      final w = (r['w'] as num).toDouble();
      final h = (r['h'] as num).toDouble();
      return Detection(
        _pretty(m['detectedClass'] as String),
        (m['confidenceInClass'] as num).toDouble(),
        Rect.fromLTWH(x, y, w, h),
      );
    }).toList()
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    return list;
  }

  static String _pretty(String label) => label
      .replaceAll('motorbike', 'motorcycle')
      .replaceAll('aeroplane', 'airplane')
      .replaceAll('pottedplant', 'potted plant')
      .replaceAll('diningtable', 'dining table')
      .replaceAll('tvmonitor', 'tv')
      .replaceAll('sofa', 'couch');

  void close() {
    _engine.close();
    _kind = null;
  }
}

// ---------------------------------------------------------------------------
// Worker isolate plumbing: results travel as plain lists (always sendable).
// ---------------------------------------------------------------------------

List<Object?> _encode(FrameResult r) => [
      [for (final d in r.detections) [d.label, d.confidence, d.box.left, d.box.top, d.box.width, d.box.height]],
      [for (final c in r.classifications) [c.label, c.confidence]],
      [for (final k in r.keypoints) [k.part, k.point.dx, k.point.dy, k.score]],
    ];

FrameResult _decode(List<Object?> m) {
  final dets = (m[0] as List).map((e) {
    final l = e as List;
    return Detection(l[0] as String, l[1] as double,
        Rect.fromLTWH(l[2] as double, l[3] as double, l[4] as double, l[5] as double));
  }).toList();
  final cls = (m[1] as List)
      .map((e) => Classification((e as List)[0] as String, e[1] as double))
      .toList();
  final kps = (m[2] as List)
      .map((e) => PoseKeypoint((e as List)[0] as String,
          Offset(e[1] as double, e[2] as double), e[3] as double))
      .toList();
  return FrameResult(detections: dets, classifications: cls, keypoints: kps);
}

/// Worker entry point (top level so it can be spawned).
Future<void> _detectorWorkerMain(SendPort toMain) async {
  final inbox = ReceivePort();
  toMain.send(inbox.sendPort);
  final core = DetectorCore();
  await for (final raw in inbox) {
    final msg = raw as List;
    final id = msg[0] as int;
    final reply = msg[1] as SendPort;
    try {
      switch (msg[2] as String) {
        case 'load':
          final kind = ModelKind.values[msg[3] as int];
          final bytes = (msg[4] as TransferableTypedData).materialize().asUint8List();
          core.load(kind, bytes, (msg[5] as List).cast<String>());
          reply.send([id, true, null]);
        case 'frame':
          final planes = [
            for (final p in (msg[3] as List)) (p as TransferableTypedData).materialize().asUint8List()
          ];
          final frame = FrameData(
            width: msg[4] as int,
            height: msg[5] as int,
            planes: planes,
            rowStrides: (msg[6] as List).cast<int>(),
            uvPixelStride: msg[7] as int,
          );
          final r = core.runFrame(frame,
              rotation: msg[8] as int, mirror: msg[9] as bool);
          reply.send([id, true, _encode(r)]);
        case 'image':
          final r = await core.runImage(msg[3] as String);
          reply.send([id, true, _encode(r)]);
        case 'close':
          core.close(); // free the native model, then end this isolate
          Isolate.exit(reply, [id, true, null]);
      }
    } catch (e) {
      reply.send([id, false, e.toString()]);
    }
  }
}

/// Runs the model on a background isolate so the UI thread never blocks on
/// inference or image conversion. Same API shape as before, but async.
class Detector {
  SendPort? _worker;
  final ReceivePort _replies = ReceivePort();
  final Map<int, Completer<Object?>> _pending = {};
  int _nextId = 0;
  ModelKind? _kind;
  bool _closed = false;

  ModelKind? get kind => _kind;
  bool get isReady => _worker != null && _kind != null && !_closed;

  Future<void> _ensureWorker() async {
    if (_worker != null) return;
    final handshake = ReceivePort();
    await Isolate.spawn(_detectorWorkerMain, handshake.sendPort,
        debugName: 'scaim-detector');
    _worker = await handshake.first as SendPort;
    handshake.close();
    _replies.listen((raw) {
      final m = raw as List;
      final c = _pending.remove(m[0] as int);
      if (c == null) return;
      if (m[1] == true) {
        c.complete(m[2]);
      } else {
        c.completeError(StateError(m[2] as String));
      }
    });
  }

  Future<Object?> _request(String op, List<Object?> args) {
    final id = _nextId++;
    final c = Completer<Object?>();
    _pending[id] = c;
    _worker!.send([id, _replies.sendPort, op, ...args]);
    return c.future;
  }

  Future<void> load(ModelKind kind) async {
    if (_closed) throw StateError('Detector is closed');
    if (isReady && _kind == kind) return;
    _kind = null;
    await _ensureWorker();
    final bytes = await rootBundle.load(kind.modelAsset);
    final labels = kind.labelsAsset == null
        ? <String>[]
        : LineSplitter.split(await rootBundle.loadString(kind.labelsAsset!))
            .map((e) => e.trim())
            .toList();
    await _request('load', [
      kind.index,
      TransferableTypedData.fromList(
          [bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)]),
      labels,
    ]);
    _kind = kind;
  }

  /// Sends one camera frame. The pixel data is copied synchronously, so the
  /// camera may reuse its buffer as soon as this returns. [rotation]/[mirror]
  /// see [TfliteEngine.frameRotation].
  Future<FrameResult> runFrame(CameraImage frame,
      {required int rotation, required bool mirror}) async {
    if (!isReady) return FrameResult.empty;
    final data = FrameData.fromCameraImage(frame);
    final planes = [
      for (final p in data.planes) TransferableTypedData.fromList([p])
    ];
    final r = await _request('frame', [
      planes,
      data.width,
      data.height,
      data.rowStrides,
      data.uvPixelStride,
      rotation,
      mirror,
    ]);
    return _decode(r as List<Object?>);
  }

  Future<FrameResult> runImage(String path) async {
    if (!isReady) throw StateError('Model is not loaded');
    final r = await _request('image', [path]);
    return _decode(r as List<Object?>);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _kind = null;
    final w = _worker;
    _worker = null;
    // The worker frees the model and exits by itself.
    w?.send([_nextId++, _replies.sendPort, 'close']);
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('Detector closed'));
    }
    _pending.clear();
    _replies.close();
  }
}
