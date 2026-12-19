import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show ValueListenable, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/app_scope.dart';
import '../../settings/app_settings.dart';
import '../../core/widgets/state_views.dart';
import '../../detection/detector.dart';
import '../../detection/name_checker.dart';
import '../../detection/postprocess.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../detection_ui/detection_widgets.dart';
import 'camera_geometry.dart';

enum _Phase { loading, denied, error, ready }

/// `--dart-define=CAMERA_STATS=true` prints detection fps/latency (for
/// measuring release builds; off by default).
const bool _statsOn = bool.fromEnvironment('CAMERA_STATS');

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

  // What the screen shows: boxes (selected one first) + sheet content.
  final ValueNotifier<_View> _view = ValueNotifier(const _View());
  final ValueNotifier<String?> _notice = ValueNotifier(null);
  Timer? _noticeTimer;
  FrameResult _raw = FrameResult.empty; // latest frame result (stable objects only)
  // An object is shown only after it was seen in 3 frames in a row.
  final StableTracker _tracker = StableTracker();
  double _rawZoom = 1; // zoom the camera had when that frame was taken
  int _epoch = 0; // bumps when the camera restarts: old results are dropped

  // Zoom
  double _minZoom = 1, _maxZoom = 1;
  final ValueNotifier<double> _zoom = ValueNotifier(1); // what the user asked
  double _appliedZoom = 1; // what the camera accepted
  double _pinchBase = 1;
  bool _zoomBusy = false;
  Timer? _zoomAnim;

  // Tap to focus
  final ValueNotifier<_Ring?> _ring = ValueNotifier(null);
  int _ringId = 0;
  Timer? _focusTimer;

  // Tap to identify
  _Selection? _sel;
  List<double>? _pendingCrop;
  _CropPurpose? _cropPurpose; // set from request until the result is handled
  Offset? _cropTap;
  int _lastCropAt = 0;
  _Selection? _toName; // on-screen object waiting for its name check
  int _nameMs = 0; // MobileNet time of the last tap
  double _viewAspect = 0.75; // upright preview width / height

  bool _processing = false;
  int _lastRun = 0;
  bool _disposed = false;
  bool _pausedByLifecycle = false;

  // "Show detection speed" (Settings > Advanced): text for the small pill.
  final ValueNotifier<String?> _speed = ValueNotifier(null);
  AppSettings? _showSpeed;
  int _lastResultAt = 0;
  double _fps = 0;

  int _statCount = 0;
  int _statMs = 0;
  int _statSince = DateTime.now().millisecondsSinceEpoch;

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
    _noticeTimer?.cancel();
    _view.dispose();
    _notice.dispose();
    _zoom.dispose();
    _speed.dispose();
    _ring.dispose();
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
      final st = AppScope.of(context).settings;
      _showSpeed = st;
      await _detector.load(st.model, threads: st.threads, xnnpack: st.xnnpack);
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
      // A fresh camera starts at its default zoom/focus: reset our side too.
      _resetControls();
      try {
        _minZoom = await controller.getMinZoomLevel();
        _maxZoom = await controller.getMaxZoomLevel();
      } catch (_) {
        _minZoom = 1;
        _maxZoom = 1; // zoom not supported: the zoom bar stays hidden
      }
      if (_disposed || !mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      _zoom.value = 1.0.clamp(_minZoom, math.max(_minZoom, _maxZoom));
      _appliedZoom = _zoom.value;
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
    _zoomAnim?.cancel();
    _focusTimer?.cancel();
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
    final sentAt = now;
    final front = desc.lensDirection == CameraLensDirection.front;
    // A pending "look closer" request uses this frame, cropped around the tap.
    final crop = _pendingCrop;
    final purpose = _cropPurpose;
    _pendingCrop = null;
    final naming = crop == null ? _toName : null;
    if (naming != null) _toName = null;
    final epoch = _epoch;
    final zoom = _appliedZoom;
    // The frame is copied synchronously inside runFrame; the heavy work then
    // happens on the detector isolate, so the UI thread stays free.
    final rotation = desc.sensorOrientation;
    final Future<FrameResult> job;
    if (naming != null) {
      job = _detector.identify(img,
          rotation: rotation, mirror: front, box: naming.det);
    } else if (crop != null && purpose == _CropPurpose.tap) {
      job = _detector.identify(img,
          rotation: rotation, mirror: front, crop: crop, point: _cropTap);
    } else {
      job = _detector.runFrame(img,
          rotation: rotation, mirror: front, crop: crop);
    }
    job.then((r) {
      if (_disposed || epoch != _epoch) return; // camera restarted meanwhile
      if (naming != null) {
        _onNamed(r, naming);
        return;
      }
      if (crop != null) {
        _onCropResult(r, purpose);
        return;
      }
      _raw = FrameResult(detections: _tracker.update(r.detections));
      _rawZoom = zoom;
      _publish();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (_lastResultAt > 0 && nowMs > _lastResultAt) {
        final inst = 1000 / (nowMs - _lastResultAt);
        _fps = _fps == 0 ? inst : _fps * 0.8 + inst * 0.2;
      }
      _lastResultAt = nowMs;
      if (_showSpeed?.showSpeed == true) {
        _speed.value = 'model ${r.inferMs} ms · frame ${r.workMs} ms · '
            '${_fps.toStringAsFixed(1)}/s · ${_detector.threads} threads · '
            '${_detector.delegateActive ? 'XNNPACK' : 'CPU'}'
            '${_nameMs > 0 ? ' · name $_nameMs ms' : ''}';
      } else if (_speed.value != null) {
        _speed.value = null;
      }
      _statCount++;
      _statMs += DateTime.now().millisecondsSinceEpoch - sentAt;
      final t = DateTime.now().millisecondsSinceEpoch;
      if ((kDebugMode || _statsOn) && t - _statSince >= 10000) {
        debugPrint('CAMERA_STATS results/s=${(_statCount * 1000 / (t - _statSince)).toStringAsFixed(1)} '
            'avgLatencyMs=${(_statMs / _statCount).round()}');
        _statCount = 0;
        _statMs = 0;
        _statSince = t;
      }
    }).catchError((Object e) {
      if (crop != null) _cropPurpose = null;
      if (naming != null) _setNotice(null);
      if (!_disposed) debugPrint('Detection failed: $e');
    }).whenComplete(() => _processing = false);
  }

  // ------------------------------------------- what is shown (boxes + sheet)

  /// Builds the display state from the latest frame: boxes moved to match the
  /// current zoom, the followed object first, others dimmed by the painter.
  void _publish() {
    if (_disposed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final dets = [
      for (final d in _raw.detections)
        Detection(d.label, d.confidence,
            rescaleForZoom(d.box, _rawZoom, _appliedZoom)),
    ];
    final sel = _sel;
    int? selIdx;
    String? selLabel;
    var lost = false;
    if (sel != null && sel.still) {
      // Named by MobileNet only: the detector cannot follow it, so just hold.
      if (now - sel.seenAt > 4000) {
        _sel = null;
      } else {
        dets.insert(0, sel.det);
        selIdx = 0;
        selLabel = sel.shownLabel;
      }
    } else if (sel != null) {
      selLabel = sel.shownLabel;
      final i = followSelection(dets, sel.det.label, sel.det.box);
      if (i != null) {
        sel.det = dets[i];
        sel.seenAt = now;
        final d = dets.removeAt(i);
        dets.insert(0, d);
        selIdx = 0;
      } else if (now - sel.seenAt < 1200) {
        // Seen a moment ago (by a close-up): keep showing it.
        dets.insert(0, sel.det);
        selIdx = 0;
      } else if (now - sel.seenAt > 4000) {
        _sel = null; // gone for good: back to all objects
        selLabel = null;
      } else {
        lost = true;
        _requestFollowCrop(sel, now);
      }
      if (selIdx != null && now - sel.seenAt > 300) {
        _requestFollowCrop(sel, now);
      }
    }
    // The followed object shows its checked name.
    final name = _sel?.name, sure = _sel?.confidence;
    if (selIdx != null && name != null && sure != null) {
      dets[selIdx] = Detection(name, sure, dets[selIdx].box);
    }
    _view.value = _View(
      result: FrameResult(detections: dets),
      selected: selIdx,
      selectedLabel: selLabel,
      lost: lost,
    );
  }

  void _requestFollowCrop(_Selection sel, int now) {
    if (_cropPurpose != null || now - _lastCropAt < 600) return;
    _lastCropAt = now;
    _cropPurpose = _CropPurpose.follow;
    _pendingCrop = cropAroundBox(sel.det.box, _viewAspect);
  }

  void _onNamed(FrameResult r, _Selection sel) {
    _nameMs = r.nameMs;
    if (_sel != sel || r.detections.length < 2) return;
    sel.setName(r.detections[1]);
    _setNotice(null);
    _publish();
  }

  void _onCropResult(FrameResult r, _CropPurpose? purpose) {
    _cropPurpose = null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (purpose == _CropPurpose.tap) {
      _nameMs = r.nameMs;
      if (r.detections.length < 2) {
        _setNotice('Not sure, move closer or zoom in');
        return;
      }
      final raw = r.detections[0];
      // Household names are never detector classes: MobileNet found it alone.
      _sel = _Selection(raw, now)
        ..still = householdNames.containsKey(raw.label)
        ..setName(r.detections[1]);
      _setNotice(null);
    } else {
      final sel = _sel;
      if (sel != null) {
        final i = followSelection(r.detections, sel.det.label, sel.det.box,
            minIou: 0.1);
        if (i != null) {
          sel.det = r.detections[i];
          sel.seenAt = now;
        }
      }
    }
    _publish();
  }

  void _setNotice(String? text, {bool autoClear = true}) {
    _noticeTimer?.cancel();
    _notice.value = text;
    if (text != null && autoClear) {
      _noticeTimer = Timer(const Duration(seconds: 3), () {
        if (!_disposed) _notice.value = null;
      });
    }
  }

  void _clearSelection() {
    _sel = null;
    _setNotice(null);
    _publish();
  }

  /// Forgets zoom, focus ring and selection (new camera, resume).
  void _resetControls() {
    _epoch++;
    _zoomAnim?.cancel();
    _focusTimer?.cancel();
    _zoomBusy = false;
    _zoom.value = 1;
    _appliedZoom = 1;
    _rawZoom = 1;
    _sel = null;
    _toName = null;
    _raw = FrameResult.empty;
    _tracker.reset();
    _pendingCrop = null;
    _cropPurpose = null;
    _cropTap = null;
    _ring.value = null;
    _setNotice(null);
    _view.value = const _View();
  }

  // ------------------------------------------------------------------- zoom

  void _requestZoom(double z) {
    if (_maxZoom - _minZoom < 0.05) return;
    _zoom.value = z.clamp(_minZoom, _maxZoom);
    _pumpZoom();
  }

  /// Sends the newest requested zoom to the camera, one call at a time, so
  /// a fast pinch never queues up dozens of platform calls.
  Future<void> _pumpZoom() async {
    if (_zoomBusy) return;
    _zoomBusy = true;
    try {
      while (!_disposed) {
        final c = _controller;
        if (c == null || !c.value.isInitialized) break;
        final target = _zoom.value;
        if ((target - _appliedZoom).abs() < 0.005) break;
        try {
          await c.setZoomLevel(target);
        } catch (_) {
          _zoom.value = _appliedZoom; // camera refused: show the real zoom
          break;
        }
        if (_controller != c) break;
        _appliedZoom = target;
        _publish(); // boxes follow the new zoom right away
      }
    } finally {
      _zoomBusy = false;
    }
  }

  /// Smooth jump for the 1x / 2x buttons.
  void _animateZoomTo(double target) {
    _zoomAnim?.cancel();
    final from = _zoom.value;
    final start = DateTime.now();
    _zoomAnim = Timer.periodic(const Duration(milliseconds: 16), (t) {
      final k = (DateTime.now().difference(start).inMilliseconds / 250)
          .clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(k);
      _requestZoom(from + (target - from) * e);
      if (k >= 1) t.cancel();
    });
  }

  // ------------------------------------------------------------ tap handling

  /// [p] is the tap in normalised preview coordinates, [screenPos] in the
  /// screen box (for the focus ring).
  void _onTap(Offset p, Offset screenPos) {
    _ring.value = _Ring(++_ringId, screenPos);
    _focusAt(p);
    _identifyAt(p);
  }

  Future<void> _focusAt(Offset p) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    // The plugin turns this preview point into sensor coordinates itself
    // (rotation, mirroring). Unsupported cameras just ignore/throw: no crash.
    try {
      await c.setFocusPoint(p);
    } catch (_) {}
    try {
      await c.setExposurePoint(p);
    } catch (_) {}
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(seconds: 4), () async {
      if (_disposed || _controller != c) return;
      // Back to continuous autofocus / auto exposure.
      try {
        await c.setFocusPoint(null);
      } catch (_) {}
      try {
        await c.setExposurePoint(null);
      } catch (_) {}
      try {
        await c.setFocusMode(FocusMode.auto);
      } catch (_) {}
    });
  }

  void _identifyAt(Offset p) {
    final v = _view.value;
    final dets = v.result.detections;
    final i = smallestUnder(dets, p);
    if (i != null) {
      if (i == v.selected) {
        _clearSelection(); // tapped the followed object again
        return;
      }
      // The list holds the shown names; follow with the detector's own one.
      final sel = _Selection(dets[i], DateTime.now().millisecondsSinceEpoch);
      _sel = sel;
      _toName = sel; // MobileNet checks this box on the next frame
      _setNotice('Checking the name…', autoClear: false);
      _publish();
      return;
    }
    // Nothing under the finger: take a closer look around it.
    if (_cropPurpose != null) return;
    _cropTap = p;
    _cropPurpose = _CropPurpose.tap;
    _pendingCrop = cropAround(p, _viewAspect);
    _setNotice('Looking closer…', autoClear: false);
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
    _viewAspect = pw / ph;
    final media = MediaQuery.of(context);
    final canZoom = _maxZoom - _minZoom >= 0.05;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Preview fills the screen (cover). Overlay shares the same box, so
        // normalised detections line up exactly with what is visible. The
        // camera applies zoom to preview and frames alike, so what the model
        // sees is what is on screen.
        LayoutBuilder(
          builder: (context, box) {
            final scale = math.max(box.maxWidth / pw, box.maxHeight / ph);
            final w = pw * scale, h = ph * scale;
            final screen = Size(box.maxWidth, box.maxHeight);
            final preview = Size(w, h);
            final visible = visibleFraction(screen, preview,
                topInset: media.padding.top + 72,
                bottomInset: box.maxHeight * 0.2);
            // Pinch and tap live on the preview only; the buttons and the
            // sheet are above it in the stack, so they never reach this.
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) =>
                  _onTap(tapToPreview(d.localPosition, screen, preview),
                      d.localPosition),
              onScaleStart: (_) => _pinchBase = _zoom.value,
              onScaleUpdate: (d) {
                if (d.pointerCount < 2 || !canZoom) return;
                _zoomAnim?.cancel();
                _requestZoom(_pinchBase * d.scale);
              },
              child: Stack(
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
                        ValueListenableBuilder<_View>(
                          valueListenable: _view,
                          builder: (_, v, __) => DetectionOverlay(
                            result: v.result,
                            selected: v.selected,
                            visibleFraction: visible,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<_Ring?>(
                    valueListenable: _ring,
                    builder: (_, ring, __) => ring == null
                        ? const SizedBox.shrink()
                        : Positioned(
                            key: ValueKey(ring.id),
                            left: ring.at.dx - 36,
                            top: ring.at.dy - 36,
                            child: _FocusRing(
                              onDone: () {
                                if (_ring.value?.id == ring.id) {
                                  _ring.value = null;
                                }
                              },
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
        // Floating controls
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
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
                if (canZoom) ...[
                  const SizedBox(height: AppSpace.s),
                  Center(
                    child: _ZoomBar(
                      zoom: _zoom,
                      presets: zoomPresets(_minZoom, _maxZoom),
                      onPreset: _animateZoomTo,
                    ),
                  ),
                ],
                ValueListenableBuilder<String?>(
                  valueListenable: _speed,
                  builder: (_, t, __) => t == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s),
                          child: Center(
                            child: Container(
                              key: const Key('speedPill'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(t,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12)),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: AppSpace.s),
                Center(
                  child: _StatusChip(
                    view: _view,
                    notice: _notice,
                    onClear: _clearSelection,
                  ),
                ),
              ],
            ),
          ),
        ),
        _ResultsSheet(
            view: _view, kind: _detector.kind, onClear: _clearSelection),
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

// ------------------------------------------------------- display-state types

enum _CropPurpose { tap, follow }

/// The object the user tapped. [det] keeps the latest box we saw.
class _Selection {
  _Selection(this.det, this.seenAt);
  Detection det; // the detector's own answer (used to follow the box)
  int seenAt; // ms
  bool still = false; // found by MobileNet alone: not followed
  String? name; // checked name and its confidence
  double? confidence;

  String get shownLabel => name ?? det.label;

  void setName(Detection shown) {
    name = shown.label;
    confidence = shown.confidence;
  }
}

class _Ring {
  const _Ring(this.id, this.at);
  final int id;
  final Offset at;
}

/// What the overlay and the sheet draw. When an object is selected it is
/// first in [result] and [selected] is 0; if it is out of view, [selected] is
/// null and [lost] is true.
class _View {
  const _View({
    this.result = FrameResult.empty,
    this.selected,
    this.selectedLabel,
    this.lost = false,
  });
  final FrameResult result;
  final int? selected;
  final String? selectedLabel;
  final bool lost;
}

/// Short focus ring: pops in, holds, fades.
class _FocusRing extends StatelessWidget {
  const _FocusRing({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1300),
        onEnd: onDone,
        builder: (_, t, __) {
          final pop = Curves.easeOut.transform((t / 0.15).clamp(0.0, 1.0));
          final opacity = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: 1.5 - 0.5 * pop,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Zoom indicator + quick buttons (only the zoom levels the device has).
class _ZoomBar extends StatelessWidget {
  const _ZoomBar(
      {required this.zoom, required this.presets, required this.onPreset});

  final ValueListenable<double> zoom;
  final List<double> presets;
  final ValueChanged<double> onPreset;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ValueListenableBuilder<double>(
      valueListenable: zoom,
      builder: (context, z, _) {
        final onPreset_ = presets.any((p) => (p - z).abs() < 0.05);
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.scrim,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in presets)
                Semantics(
                  button: true,
                  selected: (p - z).abs() < 0.05,
                  label: 'Zoom ${zoomLabel(p)}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onPreset(p),
                    child: Container(
                      constraints: const BoxConstraints(
                          minWidth: 44, minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: (p - z).abs() < 0.05
                            ? colors.detection
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        zoomLabel(p),
                        style: context.text.labelLarge?.copyWith(
                          color: (p - z).abs() < 0.05
                              ? colors.onDetection
                              : colors.onCamera,
                        ),
                      ),
                    ),
                  ),
                ),
              if (!onPreset_)
                Semantics(
                  liveRegion: true,
                  label: 'Zoom ${zoomLabel(z)}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(zoomLabel(z),
                        style: context.text.labelLarge
                            ?.copyWith(color: colors.onCamera)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One line under the zoom bar: a hint ("Not sure…") or the followed object
/// with a button that returns to all objects.
class _StatusChip extends StatelessWidget {
  const _StatusChip(
      {required this.view, required this.notice, required this.onClear});

  final ValueListenable<_View> view;
  final ValueListenable<String?> notice;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ValueListenableBuilder<String?>(
      valueListenable: notice,
      builder: (context, n, _) => ValueListenableBuilder<_View>(
        valueListenable: view,
        builder: (context, v, _) {
          final following = v.selectedLabel;
          if (n == null && following == null) return const SizedBox.shrink();
          final text = n ??
              (v.lost ? '$following is out of view' : 'Following $following');
          return Semantics(
            liveRegion: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: EdgeInsets.only(
                  left: AppSpace.m, right: following != null ? 4 : AppSpace.m),
              decoration: BoxDecoration(
                color: colors.scrim,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge
                            ?.copyWith(color: colors.onCamera)),
                  ),
                  if (following != null)
                    IconButton(
                      tooltip: 'Show all objects',
                      onPressed: onClear,
                      icon: Icon(Icons.close_rounded, color: colors.onCamera),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Draggable bottom sheet listing what the camera currently sees.
class _ResultsSheet extends StatelessWidget {
  const _ResultsSheet(
      {required this.view, required this.kind, required this.onClear});

  final ValueListenable<_View> view;
  final ModelKind? kind;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    final bottomSafe = MediaQuery.of(context).viewPadding.bottom;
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
          child: ValueListenableBuilder<_View>(
            valueListenable: view,
            builder: (context, v, _) {
              final r = v.result;
              final rows = <Widget>[];
              for (var i = 0; i < r.detections.length; i++) {
                final d = r.detections[i];
                rows.add(ConfidenceRow(
                    label: d.label,
                    confidence: d.confidence,
                    selected: v.selected == i));
              }
              final count = r.detections.length;
              final String title;
              if (v.selectedLabel != null) {
                title = v.lost
                    ? '${v.selectedLabel} is out of view'
                    : '${v.selectedLabel} selected';
              } else if (count == 0) {
                title = 'Looking for objects…';
              } else {
                title = count == 1 ? '1 object' : '$count objects';
              }
              return ListView(
                controller: controller,
                // Keep the last row clear of the gesture bar / nav buttons.
                padding: EdgeInsets.fromLTRB(
                    AppSpace.m, 0, AppSpace.m, AppSpace.l + bottomSafe),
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
                      child: Row(
                        children: [
                          Expanded(
                              child: Text(title,
                                  style: context.text.titleLarge)),
                          if (v.selectedLabel != null)
                            TextButton(
                                onPressed: onClear,
                                child: const Text('Show all')),
                        ],
                      ),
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
