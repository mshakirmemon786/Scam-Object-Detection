import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:camera/camera.dart';

import 'package:flutter/services.dart';

import 'name_checker.dart';
import 'postprocess.dart';
import 'tflite_engine.dart';

/// The box models the user can pick. [efficientdet] is the default, [ssd] is
/// "Fast mode". MobileNet is not a choice: it only double-checks names.
enum ModelKind { efficientdet, ssd }

const _namerModel = 'assets/camera/mobilenet_v1_1.0_224.tflite';
const _namerLabels = 'assets/camera/mobilenet_v1_1.0_224.txt';

extension ModelKindInfo on ModelKind {
  String get title => switch (this) {
        ModelKind.efficientdet => 'EfficientDet-Lite2',
        ModelKind.ssd => 'Fast mode (SSD MobileNet)',
      };

  String get description => switch (this) {
        ModelKind.efficientdet =>
          'Default. Most accurate of the small models. 80 everyday object types.',
        ModelKind.ssd =>
          'The older, faster model. Less accurate, misses small objects.',
      };

  String get modelAsset => switch (this) {
        ModelKind.efficientdet => 'assets/camera/efficientdet_lite2_int8.tflite',
        ModelKind.ssd => 'assets/camera/ssd_mobilenet.tflite',
      };

  String get labelsAsset => switch (this) {
        ModelKind.efficientdet => 'assets/camera/efficientdet_lite2.txt',
        ModelKind.ssd => 'assets/camera/ssd_mobilenet.txt',
      };
}

/// One detected object. [box] is normalised (0..1) in the upright image.
class Detection {
  const Detection(this.label, this.confidence, this.box);
  final String label;
  final double confidence;
  final Rect box;
}

/// Everything one inference pass can return.
class FrameResult {
  const FrameResult({
    this.detections = const [],
    this.inferMs = 0,
    this.workMs = 0,
    this.nameMs = 0,
  });

  /// Milliseconds spent inside the model (last `invoke`), in the whole worker
  /// job (image conversion + model + clean-up) and in MobileNet's name check
  /// (crop + model, all boxes of this job). 0 if not measured.
  final int inferMs;
  final int workMs;
  final int nameMs;

  final List<Detection> detections;

  bool get isEmpty => detections.isEmpty;

  static const empty = FrameResult();
}

/// The synchronous detection logic. It runs inside the worker isolate (see
/// [Detector]). Thresholds and merging rules live in [DetectionConfig] /
/// postprocess.dart (picked on the test images, not guessed).
class DetectorCore {
  final TfliteEngine _engine = TfliteEngine();
  final TfliteEngine _namer = TfliteEngine();
  ModelKind? _kind;

  bool get isReady => _engine.isLoaded && _kind != null;

  void load(ModelKind kind, Uint8List modelBytes, List<String> labels,
      {int threads = 4, bool xnnpack = true}) {
    _kind = null;
    _engine.loadModelBytes(modelBytes, labels,
        name: kind.modelAsset, threads: threads, xnnpack: xnnpack);
    _kind = kind;
  }

  void loadNamer(Uint8List modelBytes, List<String> labels, {int threads = 4}) {
    _namer.loadModelBytes(modelBytes, labels,
        name: _namerModel, threads: threads);
  }

  int get lastInvokeMs => _engine.lastInvokeMs;
  bool get usesDelegate => _engine.usesDelegate;

  FrameResult runFrame(FrameData frame,
      {required int rotation, required bool mirror, List<double>? crop}) {
    final sw = Stopwatch()..start();
    var dets = _detect(frame, rotation: rotation, mirror: mirror, crop: crop);
    if (crop != null) {
      // Boxes are relative to the crop: map them back to the whole view.
      dets = [
        for (final d in dets)
          Detection(
              d.label,
              d.confidence,
              Rect.fromLTWH(
                  crop[0] + d.box.left * crop[2],
                  crop[1] + d.box.top * crop[3],
                  d.box.width * crop[2],
                  d.box.height * crop[3])),
      ];
    }
    return FrameResult(
        detections: dets,
        inferMs: _engine.lastInvokeMs,
        workMs: sw.elapsedMilliseconds);
  }

  List<Detection> _detect(FrameData frame,
      {required int rotation, required bool mirror, List<double>? crop}) {
    final kind = _kind;
    if (kind == null || !_engine.isLoaded) return const [];
    _engine.frameRotation = rotation;
    _engine.frameMirror = mirror;
    _engine.frameCrop = crop;
    final thr = kind == ModelKind.efficientdet
        ? DetectionConfig.edCameraThreshold
        : DetectionConfig.ssdThreshold;
    return cleanDetections(
        _toDetections(kind == ModelKind.efficientdet
            ? _engine.efficientDetOnFrame(frame, threshold: thr)
            : _engine.ssdOnFrame(frame,
                threshold: thr, numResultsPerClass: 10)),
        thr);
  }

  /// A tap on the camera: the second opinion on one box.
  ///
  /// With [box] (an object already on screen) only MobileNet runs. Without it,
  /// the detector first takes a closer look at [crop] around the tapped
  /// [point]; if it finds nothing there, MobileNet may still name a household
  /// thing. The result holds [raw, shown] (the detector's own answer, used to
  /// follow the object, and what to display), or nothing.
  FrameResult identify(FrameData frame,
      {required int rotation,
      required bool mirror,
      Detection? box,
      List<double>? crop,
      Offset? point}) {
    final sw = Stopwatch()..start();
    var raw = box;
    if (raw == null) {
      final found =
          runFrame(frame, rotation: rotation, mirror: mirror, crop: crop);
      final under = [
        for (final d in found.detections)
          if (d.box.contains(point!)) d
      ]..sort((a, b) =>
          (a.box.width * a.box.height).compareTo(b.box.width * b.box.height));
      if (under.isNotEmpty) raw = under.first;
    }
    final watch = Stopwatch()..start();
    Guess look(Rect area) {
      _namer.frameRotation = rotation;
      _namer.frameMirror = mirror;
      _namer.frameCrop = [area.left, area.top, area.width, area.height];
      return Guess(_namer.labels, _namer.classifyFrame(frame));
    }

    var out = const <Detection>[];
    if (raw != null) {
      out = [raw, checkName(raw, look(padBox(raw.box, NameRules.cropPad)))];
    } else {
      final area = Rect.fromLTWH(crop![0], crop[1], crop[2], crop[3]);
      final (name, sure) = look(area).household();
      if (sure >= NameRules.rename) {
        final found = Detection(name, sure, area);
        out = [found, found];
      }
    }
    return FrameResult(
        detections: out,
        nameMs: watch.elapsedMilliseconds,
        workMs: sw.elapsedMilliseconds);
  }

  /// Detects objects in an upright image file (see
  /// [TfliteEngine.prepareImage]). Only valid for box models.
  Future<FrameResult> runImage(String path) async {
    final kind = _kind;
    if (kind == null || !_engine.isLoaded) {
      throw StateError('Model is not loaded');
    }
    // SSD / EfficientDet: whole image + 2x2 overlapping tiles for small
    // objects, merged.
    final sw = Stopwatch()..start();
    final tiles = tileRegions();
    final regions = [for (final t in tiles) [t.left, t.top, t.width, t.height]];
    final ed = kind == ModelKind.efficientdet;
    final thr = ed ? DetectionConfig.edGalleryThreshold : DetectionConfig.ssdThreshold;
    final tileThr = ed ? DetectionConfig.edTileScore : DetectionConfig.tileScore;
    final raw = ed
        ? await _engine.efficientDetOnImageRegions(path, regions, threshold: thr)
        : await _engine.ssdOnImageRegions(path, regions, threshold: thr);
    final whole = _toDetections(raw.first);
    final tileHits = <Detection>[];
    for (var i = 0; i < tiles.length; i++) {
      for (final d in _toDetections(raw[i + 1])) {
        final box = tileBoxToImage(d.box, tiles[i]);
        if (box != null) tileHits.add(Detection(d.label, d.confidence, box));
      }
    }
    final merged = mergeTiled(whole, tileHits, thr, tileScore: tileThr);
    final inferMs = _engine.lastInvokeMs;
    // Second opinion: MobileNet looks at the crop of every box.
    final watch = Stopwatch()..start();
    final probs = merged.isEmpty
        ? const <List<double>>[]
        : await _namer.classifyImageRegions(path, [
            for (final d in merged) _ltwh(padBox(d.box, NameRules.cropPad))
          ]);
    return FrameResult(
        detections: [
          for (var i = 0; i < merged.length; i++)
            checkName(merged[i], Guess(_namer.labels, probs[i]))
        ],
        nameMs: watch.elapsedMilliseconds,
        inferMs: inferMs,
        workMs: sw.elapsedMilliseconds);
  }

  static List<double> _ltwh(Rect r) => [r.left, r.top, r.width, r.height];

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
    _namer.close();
    _kind = null;
  }
}

// ---------------------------------------------------------------------------
// Worker isolate plumbing: results travel as plain lists (always sendable).
// ---------------------------------------------------------------------------

List<Object?> _encodeBox(Detection d) =>
    [d.label, d.confidence, d.box.left, d.box.top, d.box.width, d.box.height];

Detection _decodeBox(List l) => Detection(
    l[0] as String,
    l[1] as double,
    Rect.fromLTWH(
        l[2] as double, l[3] as double, l[4] as double, l[5] as double));

List<Object?> _encode(FrameResult r) => [
      [for (final d in r.detections) _encodeBox(d)],
      r.inferMs,
      r.workMs,
      r.nameMs,
    ];

FrameResult _decode(List<Object?> m) => FrameResult(
    detections: [for (final e in m[0] as List) _decodeBox(e as List)],
    inferMs: m[1] as int,
    workMs: m[2] as int,
    nameMs: m[3] as int);

FrameData _frameFrom(List msg) => FrameData(
      width: msg[4] as int,
      height: msg[5] as int,
      planes: [
        for (final p in (msg[3] as List))
          (p as TransferableTypedData).materialize().asUint8List()
      ],
      rowStrides: (msg[6] as List).cast<int>(),
      uvPixelStride: msg[7] as int,
    );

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
          core.load(kind, bytes, (msg[5] as List).cast<String>(),
              threads: msg[6] as int, xnnpack: msg[7] as bool);
          reply.send([id, true, core.usesDelegate]);
        case 'namer':
          core.loadNamer(
              (msg[3] as TransferableTypedData).materialize().asUint8List(),
              (msg[4] as List).cast<String>(),
              threads: msg[5] as int);
          reply.send([id, true, null]);
        case 'frame':
          final r = core.runFrame(_frameFrom(msg),
              rotation: msg[8] as int,
              mirror: msg[9] as bool,
              crop: (msg[10] as List?)?.cast<double>());
          reply.send([id, true, _encode(r)]);
        case 'identify':
          final point = (msg[12] as List?)?.cast<double>();
          final r = core.identify(_frameFrom(msg),
              rotation: msg[8] as int,
              mirror: msg[9] as bool,
              crop: (msg[10] as List?)?.cast<double>(),
              box: msg[11] == null ? null : _decodeBox(msg[11] as List),
              point: point == null ? null : Offset(point[0], point[1]));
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
  int _threads = 4;
  bool _xnnpack = true;
  bool _closed = false;

  /// True when the XNNPACK delegate is really running (false = plain CPU).
  bool delegateActive = false;

  ModelKind? get kind => _kind;
  int get threads => _threads;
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

  Future<void> load(ModelKind kind, {int threads = 4, bool xnnpack = true}) async {
    if (_closed) throw StateError('Detector is closed');
    if (isReady && _kind == kind && _threads == threads && _xnnpack == xnnpack) {
      return;
    }
    _threads = threads;
    _xnnpack = xnnpack;
    _kind = null;
    await _ensureWorker();
    final bytes = await rootBundle.load(kind.modelAsset);
    final labels = await _labels(kind.labelsAsset);
    final active = await _request('load', [
      kind.index,
      TransferableTypedData.fromList(
          [bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)]),
      labels,
      threads,
      xnnpack,
    ]);
    delegateActive = active == true;
    final namer = await rootBundle.load(_namerModel);
    await _request('namer', [
      TransferableTypedData.fromList(
          [namer.buffer.asUint8List(namer.offsetInBytes, namer.lengthInBytes)]),
      await _labels(_namerLabels),
      threads,
    ]);
    _kind = kind;
  }

  static Future<List<String>> _labels(String asset) async =>
      LineSplitter.split(await rootBundle.loadString(asset))
          .map((e) => e.trim())
          .toList();

  List<Object?> _frameArgs(CameraImage frame) {
    final data = FrameData.fromCameraImage(frame);
    return [
      [for (final p in data.planes) TransferableTypedData.fromList([p])],
      data.width,
      data.height,
      data.rowStrides,
      data.uvPixelStride,
    ];
  }

  /// See [DetectorCore.identify]. Copies the frame like [runFrame].
  Future<FrameResult> identify(CameraImage frame,
      {required int rotation,
      required bool mirror,
      Detection? box,
      List<double>? crop,
      Offset? point}) async {
    if (!isReady) return FrameResult.empty;
    final r = await _request('identify', [
      ..._frameArgs(frame),
      rotation,
      mirror,
      crop,
      box == null ? null : _encodeBox(box),
      point == null ? null : [point.dx, point.dy],
    ]);
    return _decode(r as List<Object?>);
  }

  /// Sends one camera frame. The pixel data is copied synchronously, so the
  /// camera may reuse its buffer as soon as this returns. [rotation]/[mirror]
  /// see [TfliteEngine.frameRotation].
  Future<FrameResult> runFrame(CameraImage frame,
      {required int rotation,
      required bool mirror,
      List<double>? crop}) async {
    if (!isReady) return FrameResult.empty;
    final r = await _request(
        'frame', [..._frameArgs(frame), rotation, mirror, crop]);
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
