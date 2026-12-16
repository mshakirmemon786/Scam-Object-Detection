import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:scaim_project/tflite_pages/camera/models.dart';

import '../tflite_engine.dart';

typedef void Callback(List<dynamic> list, int h, int w);

/// Camera preview that feeds frames to [engine].
///
/// The caller must pass an engine whose model is already loaded: frames are
/// only analysed when `engine.isLoaded` is true.
class Camera extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Callback setRecognitions;
  final String model;
  final TfliteEngine engine;

  const Camera(this.cameras, this.model, this.engine, this.setRecognitions,
      {super.key});

  @override
  _CameraState createState() => _CameraState();
}

class _CameraState extends State<Camera> {
  CameraController? controller;
  bool isDetecting = false;
  bool _disposed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() => _error = 'No camera was found on this device.');
      return;
    }
    final c = CameraController(
      widget.cameras[0],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    controller = c;
    try {
      await c.initialize();
      if (!mounted || _disposed) return;
      setState(() {});
      await c.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Camera error: ${e.description ?? e.code}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Camera error: $e');
    }
  }

  void _onFrame(CameraImage img) {
    if (isDetecting || _disposed || !widget.engine.isLoaded) return;
    isDetecting = true;
    final startTime = DateTime.now().millisecondsSinceEpoch;
    try {
      final engine = widget.engine;
      List<dynamic> recognitions;
      if (widget.model == mobilenet) {
        recognitions = engine.classifyFrame(img, numResults: 2);
      } else if (widget.model == posenet) {
        recognitions = engine.poseOnFrame(img);
      } else if (widget.model == yolo) {
        recognitions =
            engine.yoloOnFrame(img, threshold: 0.2, numResultsPerClass: 1);
      } else {
        recognitions =
            engine.ssdOnFrame(img, threshold: 0.4, numResultsPerClass: 1);
      }
      debugPrint(
          'Detection took ${DateTime.now().millisecondsSinceEpoch - startTime} ms');
      if (!_disposed && mounted) {
        widget.setRecognitions(recognitions, img.height, img.width);
      }
    } catch (e) {
      debugPrint('Detection failed: $e');
    } finally {
      isDetecting = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final c = controller;
    controller = null;
    if (c != null) {
      () async {
        try {
          if (c.value.isStreamingImages) await c.stopImageStream();
        } catch (_) {}
        await c.dispose();
      }();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    final c = controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    var tmp = MediaQuery.of(context).size;
    var screenH = math.max(tmp.height, tmp.width);
    var screenW = math.min(tmp.height, tmp.width);
    tmp = c.value.previewSize!;
    var previewH = math.max(tmp.height, tmp.width);
    var previewW = math.min(tmp.height, tmp.width);
    var screenRatio = screenH / screenW;
    var previewRatio = previewH / previewW;

    return OverflowBox(
      maxHeight:
          screenRatio > previewRatio ? screenH : screenW / previewW * previewH,
      maxWidth:
          screenRatio > previewRatio ? screenH / previewH * previewW : screenW,
      child: CameraPreview(c),
    );
  }
}
