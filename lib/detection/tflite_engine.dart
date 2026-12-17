import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/native.dart';
import 'package:image/image.dart' as img;

/// Thin wrapper over `flutter_litert` (maintained replacement of the old
/// `tflite` plugin). It reproduces the behaviour of the old plugin so the
/// existing models keep working: same pre-processing, same decoding, same
/// result maps.
///
/// Result maps:
///  * detection: `{rect: {x, y, w, h}, detectedClass, confidenceInClass}`
///    (rect values are normalised 0..1)
///  * classification: `{index, label, confidence}`
///  * pose: `{score, keypoints: {i: {x, y, part, score}}}`
class TfliteEngine {
  Interpreter? _interpreter;
  Delegate? _delegate;
  List<String> _labels = const [];
  int _inputW = 0;
  int _inputH = 0;

  /// Rotation (degrees clockwise: 0, 90, 180, 270) and mirroring that turn a
  /// raw camera frame into the upright image the user sees in the preview.
  int frameRotation = 90;
  bool frameMirror = false;

  /// Optional crop (normalised left, top, width, height in the upright view).
  /// When set, only that part of the frame is fed to the model, at a higher
  /// effective resolution. Results are then relative to the crop.
  List<double>? frameCrop;

  /// Milliseconds the last `invoke()` took (model only, no image conversion).
  int lastInvokeMs = 0;

  /// Whether the XNNPACK delegate is really running (false = plain CPU).
  bool get usesDelegate => _interpreter?.hasActiveDelegate ?? false;

  bool get isLoaded => _interpreter != null;
  int get inputWidth => _inputW;
  int get inputHeight => _inputH;
  List<String> get labels => _labels;

  /// Loads a model from [bytes] (works in any isolate, no asset bundle needed).
  ///
  /// [threads] = CPU threads; [xnnpack] = use the XNNPACK delegate (optimised
  /// CPU kernels). If the delegate cannot be applied the library falls back to
  /// the plain CPU, and if even that fails we retry with default options.
  void loadModelBytes(Uint8List bytes, List<String> labels,
      {String name = 'model', int threads = 4, bool xnnpack = true}) {
    close();
    Interpreter interpreter;
    try {
      final (options, delegate) = InterpreterFactory.create(PerformanceConfig(
          mode: xnnpack ? PerformanceMode.xnnpack : PerformanceMode.disabled,
          numThreads: threads));
      _delegate = delegate;
      interpreter = Interpreter.fromBuffer(bytes, options: options);
    } catch (e) {
      debugPrint('TfliteEngine: tuned options failed ($e); default options');
      try {
        _delegate?.delete();
      } catch (_) {}
      _delegate = null;
      interpreter = Interpreter.fromBuffer(bytes);
    }
    try {
      final shape = interpreter.getInputTensor(0).shape;
      if (shape.length != 4) {
        throw StateError('Unsupported input tensor shape $shape for $name');
      }
      _inputH = shape[1];
      _inputW = shape[2];
      _labels = labels;
    } catch (_) {
      interpreter.close();
      rethrow;
    }
    _interpreter = interpreter;
  }

  /// Loads [model] (asset path) and optional [labels] (asset path).
  /// Throws if the model cannot be loaded.
  Future<void> loadModel({required String model, String? labels}) async {
    close();
    final interpreter = await Interpreter.fromAsset(model);
    try {
      final shape = interpreter.getInputTensor(0).shape;
      if (shape.length != 4) {
        throw StateError('Unsupported input tensor shape $shape for $model');
      }
      _inputH = shape[1];
      _inputW = shape[2];
      _labels = labels == null
          ? const []
          : LineSplitter.split(await rootBundle.loadString(labels))
              .map((e) => e.trim())
              .toList();
    } catch (_) {
      interpreter.close();
      rethrow;
    }
    _interpreter = interpreter;
    debugPrint('TfliteEngine: loaded $model input=${_inputW}x$_inputH '
        'outputs=${interpreter.getOutputTensors().map((t) => t.shape).toList()}');
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
    try {
      _delegate?.delete();
    } catch (_) {}
    _delegate = null;
  }

  // ---------------------------------------------------------------------
  // Public inference API
  // ---------------------------------------------------------------------

  /// SSD MobileNet detection on an image file (gallery).
  Future<List<Map<String, dynamic>>> ssdOnImage(
    String path, {
    double mean = 127.5,
    double std = 127.5,
    double threshold = 0.1,
    int numResultsPerClass = 5,
  }) async {
    final rgb = await _imageFileToRgb(path, _inputW, _inputH);
    return _ssd(rgb, mean, std, threshold, numResultsPerClass);
  }

  /// SSD MobileNet on the whole image (first entry) and on each of [regions]
  /// (normalised left, top, width, height; used for tiles). The file is decoded
  /// once. Every result list is relative to its own region.
  Future<List<List<Map<String, dynamic>>>> ssdOnImageRegions(
    String path,
    List<List<double>> regions, {
    double mean = 127.5,
    double std = 127.5,
    double threshold = 0.5,
    int numResultsPerClass = 10,
  }) async {
    final inputs = await _imageFileToRgbRegions(
        path, _inputW, _inputH, [const [0.0, 0.0, 1.0, 1.0], ...regions]);
    return [
      for (final rgb in inputs) _ssd(rgb, mean, std, threshold, numResultsPerClass)
    ];
  }

  /// EfficientDet-Lite2 on the whole image (first entry) and on each of
  /// [regions] (see [ssdOnImageRegions]). Same output layout as SSD, but the
  /// labels file has no leading background line.
  Future<List<List<Map<String, dynamic>>>> efficientDetOnImageRegions(
    String path,
    List<List<double>> regions, {
    double threshold = 0.35,
  }) async {
    final inputs = await _imageFileToRgbRegions(
        path, _inputW, _inputH, [const [0.0, 0.0, 1.0, 1.0], ...regions]);
    return [
      for (final rgb in inputs)
        _ssd(rgb, 127.5, 127.5, threshold, 25, labelOffset: 0)
    ];
  }

  List<Map<String, dynamic>> efficientDetOnFrame(
    FrameData frame, {
    double threshold = 0.4,
  }) {
    final rgb = _frameToRgb(frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop);
    return _ssd(rgb, 127.5, 127.5, threshold, 25, labelOffset: 0);
  }

  /// Tiny YOLOv2 detection on an image file (gallery).
  Future<List<Map<String, dynamic>>> yoloOnImage(
    String path, {
    double mean = 0.0,
    double std = 255.0,
    double threshold = 0.3,
    int numResultsPerClass = 5,
  }) async {
    final rgb = await _imageFileToRgb(path, _inputW, _inputH);
    return _yolo(rgb, mean, std, threshold, numResultsPerClass);
  }

  List<Map<String, dynamic>> ssdOnFrame(
    FrameData frame, {
    double mean = 127.5,
    double std = 127.5,
    double threshold = 0.1,
    int numResultsPerClass = 5,
  }) {
    final rgb = _frameToRgb(frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop);
    return _ssd(rgb, mean, std, threshold, numResultsPerClass);
  }

  List<Map<String, dynamic>> yoloOnFrame(
    FrameData frame, {
    double mean = 0.0,
    double std = 255.0,
    double threshold = 0.3,
    int numResultsPerClass = 5,
  }) {
    final rgb = _frameToRgb(frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop);
    return _yolo(rgb, mean, std, threshold, numResultsPerClass);
  }

  /// Image classification (MobileNet).
  List<Map<String, dynamic>> classifyFrame(
    FrameData frame, {
    double mean = 117.0,
    double std = 1.0,
    int numResults = 5,
    double threshold = 0.1,
  }) {
    final rgb = _frameToRgb(frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop);
    _invoke(rgb, mean, std);
    final probs = _output(0);
    final idx = List<int>.generate(probs.length, (i) => i)
      ..sort((a, b) => probs[b].compareTo(probs[a]));
    final results = <Map<String, dynamic>>[];
    for (final i in idx.take(numResults)) {
      if (probs[i] < threshold) break;
      results.add({
        'index': i,
        'label': i < _labels.length ? _labels[i] : 'unknown',
        'confidence': probs[i],
      });
    }
    return results;
  }

  static const List<String> _poseParts = [
    'nose',
    'leftEye',
    'rightEye',
    'leftEar',
    'rightEar',
    'leftShoulder',
    'rightShoulder',
    'leftElbow',
    'rightElbow',
    'leftWrist',
    'rightWrist',
    'leftHip',
    'rightHip',
    'leftKnee',
    'rightKnee',
    'leftAnkle',
    'rightAnkle',
  ];

  /// PoseNet. NOTE: single-person decoding (best keypoint per part) only.
  List<Map<String, dynamic>> poseOnFrame(
    FrameData frame, {
    double mean = 127.5,
    double std = 127.5,
    double threshold = 0.5,
  }) {
    final rgb = _frameToRgb(frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop);
    _invoke(rgb, mean, std);
    final interpreter = _interpreter!;
    // heatmaps [1,H,W,17] and offsets [1,H,W,34]
    int heatIdx = -1, offIdx = -1;
    final outs = interpreter.getOutputTensors();
    for (var i = 0; i < outs.length; i++) {
      final s = outs[i].shape;
      if (s.length == 4 && s[3] == 17) heatIdx = i;
      if (s.length == 4 && s[3] == 34) offIdx = i;
    }
    if (heatIdx < 0 || offIdx < 0) {
      throw StateError('Unexpected PoseNet outputs: '
          '${outs.map((t) => t.shape).toList()}');
    }
    final hs = outs[heatIdx].shape;
    final gh = hs[1], gw = hs[2];
    final heat = _output(heatIdx);
    final off = _output(offIdx);

    final keypoints = <int, Map<String, dynamic>>{};
    double total = 0;
    for (var k = 0; k < 17; k++) {
      double best = -1e9;
      int by = 0, bx = 0;
      for (var y = 0; y < gh; y++) {
        for (var x = 0; x < gw; x++) {
          final v = heat[(y * gw + x) * 17 + k];
          if (v > best) {
            best = v;
            by = y;
            bx = x;
          }
        }
      }
      final score = _sigmoid(best);
      if (score < threshold) continue;
      final oy = off[(by * gw + bx) * 34 + k];
      final ox = off[(by * gw + bx) * 34 + 17 + k];
      final yPix = by / (gh - 1) * _inputH + oy;
      final xPix = bx / (gw - 1) * _inputW + ox;
      keypoints[k] = {
        'x': (xPix / _inputW).clamp(0.0, 1.0),
        'y': (yPix / _inputH).clamp(0.0, 1.0),
        'part': _poseParts[k],
        'score': score,
      };
      total += score;
    }
    if (keypoints.isEmpty) return [];
    return [
      {'score': total / keypoints.length, 'keypoints': keypoints}
    ];
  }

  // ---------------------------------------------------------------------
  // Decoders
  // ---------------------------------------------------------------------

  List<Map<String, dynamic>> _ssd(Uint8List rgb, double mean, double std,
      double threshold, int numResultsPerClass,
      {int labelOffset = 1}) {
    _invoke(rgb, mean, std);
    final interpreter = _interpreter!;
    final outs = interpreter.getOutputTensors();
    // Expected (TFLite_Detection_PostProcess): boxes [1,N,4], classes [1,N],
    // scores [1,N], count [1].
    if (outs.length < 4) {
      throw StateError(
          'Unexpected SSD outputs: ${outs.map((t) => t.shape).toList()}');
    }
    final boxes = _output(0);
    var classes = _output(1);
    var scores = _output(2);
    // Order is boxes, classes, scores, count (checked on EfficientDet-Lite2 and
    // both SSDs). Guard: scores are never above 1 and classes are whole
    // numbers, so swap if the two arrays came the other way round.
    if (scores.any((v) => v > 1.0001) && classes.every((v) => v >= 0 && v <= 1.0001)) {
      final t = classes;
      classes = scores;
      scores = t;
    }
    final count = _output(3).isEmpty ? scores.length : _output(3)[0].round();
    final n = math.min(count, scores.length);

    final perClass = <int, int>{};
    final results = <Map<String, dynamic>>[];
    for (var i = 0; i < n; i++) {
      final score = scores[i];
      if (score < threshold) continue;
      final cls = classes[i].round();
      final seen = perClass[cls] ?? 0;
      if (seen >= numResultsPerClass) continue;
      perClass[cls] = seen + 1;
      final ymin = boxes[4 * i].clamp(0.0, 1.0);
      final xmin = boxes[4 * i + 1].clamp(0.0, 1.0);
      final ymax = boxes[4 * i + 2].clamp(0.0, 1.0);
      final xmax = boxes[4 * i + 3].clamp(0.0, 1.0);
      // SSD label file has a leading "???" (background) line -> offset of 1;
      // EfficientDet's labelmap is indexed directly by the class output.
      final labelIdx = cls + labelOffset;
      results.add({
        'rect': {
          'x': xmin,
          'y': ymin,
          'w': math.max(0.0, xmax - xmin),
          'h': math.max(0.0, ymax - ymin),
        },
        'confidenceInClass': score,
        'detectedClass':
            labelIdx < _labels.length ? _labels[labelIdx] : 'unknown',
      });
    }
    return results;
  }

  static const List<double> _anchors = [
    0.57273, 0.677385, 1.87446, 2.06253, 3.33843, 5.47434, 7.88282, 3.52778,
    9.77052, 9.16828
  ];

  List<Map<String, dynamic>> _yolo(Uint8List rgb, double mean, double std,
      double threshold, int numResultsPerClass) {
    _invoke(rgb, mean, std);
    final shape = _interpreter!.getOutputTensor(0).shape; // [1,G,G,B*(C+5)]
    final grid = shape[1];
    const boxesPerCell = 5;
    final numClasses = shape[3] ~/ boxesPerCell - 5;
    final out = _output(0);
    final blockW = _inputW / grid;
    final blockH = _inputH / grid;

    final candidates = <_Cand>[];
    final cls = List<double>.filled(numClasses, 0);
    for (var y = 0; y < grid; y++) {
      for (var x = 0; x < grid; x++) {
        for (var b = 0; b < boxesPerCell; b++) {
          final base = ((y * grid + x) * shape[3]) + (numClasses + 5) * b;
          final conf = _sigmoid(out[base + 4]);
          double maxLogit = -1e30;
          for (var c = 0; c < numClasses; c++) {
            cls[c] = out[base + 5 + c];
            if (cls[c] > maxLogit) maxLogit = cls[c];
          }
          double sum = 0;
          for (var c = 0; c < numClasses; c++) {
            cls[c] = math.exp(cls[c] - maxLogit);
            sum += cls[c];
          }
          int best = 0;
          for (var c = 1; c < numClasses; c++) {
            if (cls[c] > cls[best]) best = c;
          }
          final confInClass = cls[best] / sum * conf;
          if (confInClass <= threshold) continue;
          final xPos = (x + _sigmoid(out[base])) * blockW;
          final yPos = (y + _sigmoid(out[base + 1])) * blockH;
          final w = math.exp(out[base + 2]) * _anchors[2 * b] * blockW;
          final h = math.exp(out[base + 3]) * _anchors[2 * b + 1] * blockH;
          final left = math.max(0.0, xPos - w / 2);
          final top = math.max(0.0, yPos - h / 2);
          final right = math.min(_inputW - 1.0, xPos + w / 2);
          final bottom = math.min(_inputH - 1.0, yPos + h / 2);
          candidates.add(_Cand(best, confInClass, left / _inputW, top / _inputH,
              right / _inputW, bottom / _inputH));
        }
      }
    }

    // per-class greedy NMS (IoU 0.5), keep at most numResultsPerClass
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final kept = <_Cand>[];
    final perClass = <int, int>{};
    for (final c in candidates) {
      if ((perClass[c.cls] ?? 0) >= numResultsPerClass) continue;
      final overlaps = kept.any((k) => k.cls == c.cls && _iou(k, c) > 0.5);
      if (overlaps) continue;
      kept.add(c);
      perClass[c.cls] = (perClass[c.cls] ?? 0) + 1;
    }
    return kept
        .map((c) => {
              'rect': {
                'x': c.l,
                'y': c.t,
                'w': c.r - c.l,
                'h': c.b - c.t,
              },
              'confidenceInClass': c.score,
              'detectedClass': c.cls < _labels.length ? _labels[c.cls] : 'unknown',
            })
        .toList();
  }

  // ---------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------

  void _invoke(Uint8List rgb, double mean, double std) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Model is not loaded');
    }
    final input = interpreter.getInputTensor(0);
    Uint8List bytes;
    if (input.type == TensorType.uint8) {
      bytes = rgb;
    } else if (input.type == TensorType.float32) {
      final f = Float32List(rgb.length);
      for (var i = 0; i < rgb.length; i++) {
        f[i] = (rgb[i] - mean) / std;
      }
      bytes = f.buffer.asUint8List();
    } else {
      throw StateError('Unsupported input type ${input.type}');
    }
    input.data = bytes;
    final sw = Stopwatch()..start();
    interpreter.invoke();
    lastInvokeMs = sw.elapsedMilliseconds;
  }

  Float32List _output(int index) {
    final raw = _interpreter!.getOutputTensor(index).data;
    final copy = Uint8List.fromList(raw); // aligned copy
    return copy.buffer.asFloat32List();
  }

  static double _sigmoid(double x) => 1.0 / (1.0 + math.exp(-x));

  static double _iou(_Cand a, _Cand b) {
    final il = math.max(a.l, b.l), it = math.max(a.t, b.t);
    final ir = math.min(a.r, b.r), ib = math.min(a.b, b.b);
    final iw = math.max(0.0, ir - il), ih = math.max(0.0, ib - it);
    final inter = iw * ih;
    final union = (a.r - a.l) * (a.b - a.t) + (b.r - b.l) * (b.b - b.t) - inter;
    return union <= 0 ? 0 : inter / union;
  }

  /// Decodes + stretches the image file to [w]x[h] RGB (old plugin behaviour:
  /// no letterboxing). Runs off the UI isolate.
  static Future<Uint8List> _imageFileToRgb(String path, int w, int h) {
    return Isolate.run(() {
      final bytes = File(path).readAsBytesSync();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw StateError('Could not decode image: $path');
      }
      final resized = img.copyResize(decoded,
          width: w, height: h, interpolation: img.Interpolation.linear);
      final rgb = resized.convert(numChannels: 3);
      return rgb.getBytes(order: img.ChannelOrder.rgb);
    });
  }

  /// Decodes the file once and returns one stretched RGB buffer per region
  /// (normalised left, top, width, height). Runs off the calling isolate.
  static Future<List<Uint8List>> _imageFileToRgbRegions(
      String path, int w, int h, List<List<double>> regions) {
    return Isolate.run(() {
      final decoded = img.decodeImage(File(path).readAsBytesSync());
      if (decoded == null) {
        throw StateError('Could not decode image: $path');
      }
      final out = <Uint8List>[];
      for (final r in regions) {
        final x = (r[0] * decoded.width).round().clamp(0, decoded.width - 1);
        final y = (r[1] * decoded.height).round().clamp(0, decoded.height - 1);
        final cw = (r[2] * decoded.width).round().clamp(1, decoded.width - x);
        final ch = (r[3] * decoded.height).round().clamp(1, decoded.height - y);
        final part = (x == 0 && y == 0 && cw == decoded.width && ch == decoded.height)
            ? decoded
            : img.copyCrop(decoded, x: x, y: y, width: cw, height: ch);
        final resized = img.copyResize(part,
            width: w, height: h, interpolation: img.Interpolation.linear);
        out.add(resized
            .convert(numChannels: 3)
            .getBytes(order: img.ChannelOrder.rgb));
      }
      return out;
    });
  }

  /// YUV420 camera frame -> RGB [outW]x[outH], rotated 90 degrees clockwise
  /// (sensor landscape -> portrait), like the old plugin did.
  static Uint8List _frameToRgb(
      FrameData frame, int outW, int outH, int rotation, bool mirror,
      [List<double>? crop]) {
    if (frame.planes.length < 3) {
      throw StateError('Expected a 3-plane YUV420 frame, got '
          '${frame.planes.length} plane(s)');
    }
    final width = frame.width, height = frame.height;
    final yBytes = frame.planes[0], uBytes = frame.planes[1], vBytes = frame.planes[2];
    final yRow = frame.rowStrides[0];
    final uvRow = frame.rowStrides[1];
    final uvPix = frame.uvPixelStride;
    final swap = rotation == 90 || rotation == 270;
    final rw = swap ? height : width; // upright (rotated) frame size
    final rh = swap ? width : height;
    final out = Uint8List(outW * outH * 3);
    var o = 0;
    // Crop window in upright pixels (the whole frame when there is no crop).
    final cx0 = crop == null ? 0.0 : crop[0] * rw;
    final cy0 = crop == null ? 0.0 : crop[1] * rh;
    final cw = crop == null ? rw.toDouble() : crop[2] * rw;
    final ch = crop == null ? rh.toDouble() : crop[3] * rh;
    for (var oy = 0; oy < outH; oy++) {
      final ry = math.max(0, math.min(rh - 1, (cy0 + oy * ch / outH).floor()));
      for (var ox = 0; ox < outW; ox++) {
        var rx = math.max(0, math.min(rw - 1, (cx0 + ox * cw / outW).floor()));
        if (mirror) rx = rw - 1 - rx;
        int srcX, srcY;
        switch (rotation) {
          case 90: // clockwise
            srcX = ry;
            srcY = height - 1 - rx;
            break;
          case 270: // counter-clockwise
            srcX = width - 1 - ry;
            srcY = rx;
            break;
          case 180:
            srcX = width - 1 - rx;
            srcY = height - 1 - ry;
            break;
          default:
            srcX = rx;
            srcY = ry;
        }
        final yv = yBytes[srcY * yRow + srcX];
        final uvIndex = (srcY >> 1) * uvRow + (srcX >> 1) * uvPix;
        final u = uBytes[uvIndex] - 128;
        final v = vBytes[uvIndex] - 128;
        final r = yv + 1.402 * v;
        final g = yv - 0.344136 * u - 0.714136 * v;
        final b = yv + 1.772 * u;
        out[o++] = r < 0 ? 0 : (r > 255 ? 255 : r.toInt());
        out[o++] = g < 0 ? 0 : (g > 255 ? 255 : g.toInt());
        out[o++] = b < 0 ? 0 : (b > 255 ? 255 : b.toInt());
      }
    }
    return out;
  }

  /// Decodes [srcPath], applies the EXIF orientation, shrinks the longest side
  /// to at most [maxSide] and writes an upright JPEG into [outDir]. Boxes
  /// computed on the returned file are therefore exactly what is displayed.
  ///
  /// Big photos are decoded by the platform codec **at the reduced size**
  /// (JPEG decoders can skip most of the work that way), which is much faster
  /// than decoding 27 megapixels in Dart. If that fails for any reason the
  /// slower pure-Dart path is used.
  static Future<PreparedImage> prepareImage(String srcPath, String outDir,
      {int maxSide = 1600}) async {
    try {
      return await _prepareFast(srcPath, outDir, maxSide);
    } catch (_) {
      return _prepareSlow(srcPath, outDir, maxSide);
    }
  }

  static Future<PreparedImage> _prepareFast(
      String srcPath, String outDir, int maxSide) async {
    final bytes = await File(srcPath).readAsBytes();
    // NOTE: the Android codec already applies the EXIF orientation (checked
    // with EXIF 3/6/8 test photos), so no rotation is done here.
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final w = descriptor.width, h = descriptor.height;
      if (w <= 0 || h <= 0) throw StateError('no size');
      final scale = math.min(1.0, maxSide / math.max(w, h));
      final codec = await descriptor.instantiateCodec(
        targetWidth: scale < 1 ? math.max(1, (w * scale).round()) : null,
        targetHeight: scale < 1 ? math.max(1, (h * scale).round()) : null,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final iw = image.width, ih = image.height;
      image.dispose();
      codec.dispose();
      if (data == null) throw StateError('no pixels');
      final rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      return await Isolate.run(() {
        var im = img.Image.fromBytes(
            width: iw,
            height: ih,
            bytes: rgba.buffer,
            bytesOffset: rgba.offsetInBytes,
            numChannels: 4,
            order: img.ChannelOrder.rgba);
        im = im.convert(numChannels: 3);
        final outPath =
            '$outDir/scan_${DateTime.now().microsecondsSinceEpoch}.jpg';
        File(outPath).writeAsBytesSync(img.encodeJpg(im, quality: 90));
        return PreparedImage(outPath, im.width, im.height);
      });
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  static Future<PreparedImage> _prepareSlow(
      String srcPath, String outDir, int maxSide) {
    return Isolate.run(() {
      final bytes = File(srcPath).readAsBytesSync();
      var decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw StateError('Could not decode image: $srcPath');
      }
      decoded = img.bakeOrientation(decoded);
      final longest = math.max(decoded.width, decoded.height);
      if (longest > maxSide) {
        final scale = maxSide / longest;
        decoded = img.copyResize(decoded,
            width: (decoded.width * scale).round(),
            height: (decoded.height * scale).round(),
            interpolation: img.Interpolation.average);
      }
      final outPath =
          '$outDir/scan_${DateTime.now().microsecondsSinceEpoch}.jpg';
      File(outPath).writeAsBytesSync(img.encodeJpg(decoded, quality: 90));
      return PreparedImage(outPath, decoded.width, decoded.height);
    });
  }
}

/// A camera frame in a form that can be sent to another isolate.
class FrameData {
  FrameData({
    required this.width,
    required this.height,
    required this.planes,
    required this.rowStrides,
    required this.uvPixelStride,
  });

  final int width;
  final int height;
  final List<Uint8List> planes;
  final List<int> rowStrides;
  final int uvPixelStride;

  factory FrameData.fromCameraImage(CameraImage i) => FrameData(
        width: i.width,
        height: i.height,
        planes: [for (final p in i.planes) p.bytes],
        rowStrides: [for (final p in i.planes) p.bytesPerRow],
        uvPixelStride: i.planes.length > 1 ? (i.planes[1].bytesPerPixel ?? 1) : 1,
      );
}

/// An upright, size-limited copy of a picked image.
class PreparedImage {
  const PreparedImage(this.path, this.width, this.height);
  final String path;
  final int width;
  final int height;
}

class _Cand {
  final int cls;
  final double score, l, t, r, b;
  _Cand(this.cls, this.score, this.l, this.t, this.r, this.b);
}
