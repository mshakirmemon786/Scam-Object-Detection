import 'dart:ui';

import 'package:camera/camera.dart';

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

/// Typed facade over [TfliteEngine]. Thresholds are the ones the original app
/// used; tuning them is a separate task (Phase 3).
class Detector {
  final TfliteEngine _engine = TfliteEngine();
  ModelKind? _kind;

  ModelKind? get kind => _kind;
  bool get isReady => _engine.isLoaded && _kind != null;

  Future<void> load(ModelKind kind) async {
    if (isReady && _kind == kind) return;
    _kind = null;
    await _engine.loadModel(
        model: kind.modelAsset, labels: kind.labelsAsset);
    _kind = kind;
  }

  /// [rotation]/[mirror]: see [TfliteEngine.frameRotation].
  FrameResult runFrame(CameraImage frame,
      {required int rotation, required bool mirror}) {
    final kind = _kind;
    if (kind == null || !_engine.isLoaded) return FrameResult.empty;
    _engine.frameRotation = rotation;
    _engine.frameMirror = mirror;
    switch (kind) {
      case ModelKind.ssd:
        return FrameResult(
            detections: _toDetections(
                _engine.ssdOnFrame(frame, threshold: 0.4, numResultsPerClass: 1)));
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
