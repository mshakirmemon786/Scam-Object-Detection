import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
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
/// MobileNet (name check) returns plain class probabilities.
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

  /// MobileNet: class probabilities for [frameCrop] of a camera frame.
  List<double> classifyFrame(FrameData frame) => _classify(_frameToRgb(
      frame, _inputW, _inputH, frameRotation, frameMirror, frameCrop));

  /// MobileNet: class probabilities for each region of an image file.
  Future<List<List<double>>> classifyImageRegions(
      String path, List<List<double>> regions) async {
    final inputs =
        await _imageFileToRgbRegions(path, _inputW, _inputH, regions);
    return [for (final rgb in inputs) _classify(rgb)];
  }

  /// This MobileNet v1 float model takes pixels in -1..1.
  List<double> _classify(Uint8List rgb) {
    _invoke(rgb, 127.5, 127.5);
    return _output(0).toList();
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
