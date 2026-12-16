import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/app_scope.dart';
import '../../core/widgets/state_views.dart';
import '../../detection/detector.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../detection_ui/detection_widgets.dart';

enum _Phase { loading, denied, error, ready }

/// Full-screen live camera with detection boxes and a draggable result sheet.
class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  final Detector _detector = Detector();

  _Phase _phase = _Phase.loading;
  String _message = '';
  bool _permanentlyDenied = false;

  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  CameraController? _controller;
  FlashMode _flash = FlashMode.off;
  bool _switching = false;

  final ValueNotifier<FrameResult> _result = ValueNotifier(FrameResult.empty);
  bool _processing = false;
  int _lastRun = 0;
  bool _disposed = false;
  bool _pausedByLifecycle = false;

  static const _minFrameGapMs = 100; // keeps the UI thread breathing

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _closeCamera();
    _detector.close();
    _result.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_phase != _Phase.ready) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pausedByLifecycle = true;
      _closeCamera();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _pausedByLifecycle) {
      _pausedByLifecycle = false;
      _openCamera(_cameras[_cameraIndex]);
    }
  }

  // ---------------------------------------------------------------- startup

  /// 1) load the model  2) ask for camera permission  3) open the camera.
  /// Frames are only analysed after step 1 has finished.
  Future<void> _start() async {
    setState(() {
      _phase = _Phase.loading;
      _message = 'Preparing…';
    });
    try {
      await _detector.load(AppScope.of(context).settings.model);
    } catch (e) {
      debugPrint('Model load failed: $e');
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _message = 'The detection model could not be loaded.';
      });
      return;
    }
    if (!mounted) return;

    final status = await Permission.camera.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(() {
        _phase = _Phase.denied;
        _permanentlyDenied = status.isPermanentlyDenied;
      });
      return;
    }

    try {
      _cameras = await availableCameras();
    } catch (_) {
      _cameras = const [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      setState(() {
        _phase = _Phase.error;
        _message = 'No camera was found on this device.';
      });
      return;
    }
    final back = _cameras
        .indexWhere((c) => c.lensDirection == CameraLensDirection.back);
    _cameraIndex = back >= 0 ? back : 0;
    await _openCamera(_cameras[_cameraIndex]);
  }

  Future<void> _openCamera(CameraDescription desc) async {
    await _closeCamera();
    final controller = CameraController(
      desc,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (_disposed || !mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {}
      _flash = FlashMode.off;
      _result.value = FrameResult.empty;
      setState(() => _phase = _Phase.ready);
      await controller.startImageStream((img) => _onFrame(img, desc));
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('permission') ||
          e.code.toLowerCase().contains('denied');
      setState(() {
        _phase = denied ? _Phase.denied : _Phase.error;
        _message = 'The camera could not be started (${e.code}).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _message = 'The camera could not be started.';
      });
    }
  }

  Future<void> _closeCamera() async {
    final c = _controller;
    _controller = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    try {
      await c.dispose();
    } catch (_) {}
  }

  // ----------------------------------------------------------------- frames

  void _onFrame(CameraImage img, CameraDescription desc) {
    if (_processing || _disposed || !_detector.isReady) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastRun < _minFrameGapMs) return;
    _processing = true;
    _lastRun = now;
    final front = desc.lensDirection == CameraLensDirection.front;
    // The frame is copied synchronously inside runFrame; the heavy work then
    // happens on the detector isolate, so the UI thread stays free.
    _detector
        .runFrame(img, rotation: desc.sensorOrientation, mirror: front)
        .then((r) {
      if (!_disposed) _result.value = r;
    }).catchError((Object e) {
      debugPrint('Detection failed: $e');
    }).whenComplete(() => _processing = false);
  }

  // --------------------------------------------------------------- controls

  Future<void> _toggleFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final next = _flash == FlashMode.torch ? FlashMode.off : FlashMode.torch;
    try {
      await c.setFlashMode(next);
      if (mounted) setState(() => _flash = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Flash is not available on this camera.')));
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _switching) return;
    setState(() => _switching = true);
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _openCamera(_cameras[_cameraIndex]);
    if (mounted) setState(() => _switching = false);
  }

  bool get _canFlash =>
      _cameras.isNotEmpty &&
      _cameras[_cameraIndex].lensDirection == CameraLensDirection.back;

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.cameraBackdrop,
      extendBodyBehindAppBar: true,
      body: switch (_phase) {
        _Phase.ready => _buildCamera(context),
        _Phase.loading => _Centered(
            child: LoadingState(message: _message),
          ),
        _Phase.denied => _Centered(
            child: PermissionDeniedState(
              title: 'Camera access is off',
              message:
                  'Scaim needs the camera to find objects live. Your video never leaves your phone.',
              permanentlyDenied: _permanentlyDenied,
              onRequest: _start,
              onOpenSettings: openAppSettings,
            ),
          ),
        _Phase.error => _Centered(
            child: ErrorState(
              title: 'Camera problem',
              message: _message,
              onAction: _start,
            ),
          ),
      },
    );
  }

  Widget _buildCamera(BuildContext context) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const _Centered(child: LoadingState());
    }
    final ps = c.value.previewSize!;
    // previewSize is in sensor (landscape) space; the screen is portrait.
    final pw = math.min(ps.width, ps.height);
    final ph = math.max(ps.width, ps.height);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Preview fills the screen (cover). Overlay shares the same box, so
        // normalised detections line up exactly with what is visible.
        LayoutBuilder(
          builder: (context, box) {
            final scale = math.max(box.maxWidth / pw, box.maxHeight / ph);
            final w = pw * scale, h = ph * scale;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: (box.maxWidth - w) / 2,
                  top: (box.maxHeight - h) / 2,
                  width: w,
                  height: h,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CameraPreview(c),
                      ValueListenableBuilder<FrameResult>(
                        valueListenable: _result,
                        builder: (_, r, __) => DetectionOverlay(result: r),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        // Floating controls
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RoundControl(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                if (_canFlash) ...[
                  _RoundControl(
                    icon: _flash == FlashMode.torch
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    tooltip: _flash == FlashMode.torch
                        ? 'Turn flash off'
                        : 'Turn flash on',
                    active: _flash == FlashMode.torch,
                    onPressed: _toggleFlash,
                  ),
                  const SizedBox(width: AppSpace.s + 4),
                ],
                if (_cameras.length > 1)
                  _RoundControl(
                    icon: Icons.cameraswitch_rounded,
                    tooltip: 'Switch camera',
                    onPressed: _switching ? null : _switchCamera,
                  ),
              ],
            ),
          ),
        ),
        _ResultsSheet(result: _result, kind: _detector.kind),
      ],
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // These states use the normal themed surface, with a back button.
    return Container(
      color: context.scheme.surfaceContainerLowest,
      child: SafeArea(
        child: Stack(
          children: [
            Center(child: child),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s),
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: active ? colors.detection : colors.scrim,
        shape: const CircleBorder(),
        child: InkResponse(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: kMinTouch,
            height: kMinTouch,
            child: Tooltip(
              message: tooltip,
              child: Icon(icon,
                  color: active ? colors.onDetection : colors.onCamera),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draggable bottom sheet listing what the camera currently sees.
class _ResultsSheet extends StatelessWidget {
  const _ResultsSheet({required this.result, required this.kind});

  final ValueNotifier<FrameResult> result;
  final ModelKind? kind;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return DraggableScrollableSheet(
      initialChildSize: 0.2,
      minChildSize: 0.12,
      maxChildSize: 0.6,
      snap: true,
      snapSizes: const [0.2, 0.6],
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.sheet)),
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: ValueListenableBuilder<FrameResult>(
            valueListenable: result,
            builder: (context, r, _) {
              final rows = <Widget>[];
              for (final d in r.detections) {
                rows.add(ConfidenceRow(
                    label: d.label, confidence: d.confidence));
              }
              for (final c in r.classifications) {
                rows.add(ConfidenceRow(
                    label: c.label, confidence: c.confidence));
              }
              final count = r.detections.length +
                  r.classifications.length +
                  (r.keypoints.isEmpty ? 0 : 1);
              final String title;
              if (count == 0) {
                title = 'Looking for objects…';
              } else if (r.keypoints.isNotEmpty) {
                title = '${r.keypoints.length} body points';
              } else {
                title = count == 1 ? '1 object' : '$count objects';
              }
              return ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.m, 0, AppSpace.m, AppSpace.l),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.symmetric(vertical: AppSpace.s + 4),
                      decoration: BoxDecoration(
                        color: scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    header: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.xs, vertical: AppSpace.xs),
                      child: Text(title, style: context.text.titleLarge),
                    ),
                  ),
                  if (count == 0)
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.xs),
                      child: Text(
                        'Move closer, hold steady and make sure there is enough light.',
                        style: context.text.bodyMedium
                            ?.copyWith(color: context.appColors.muted),
                      ),
                    ),
                  ...rows,
                ],
              );
            },
          ),
        );
      },
    );
  }
}
