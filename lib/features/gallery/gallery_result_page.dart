import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_scope.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/state_views.dart';
import '../../detection/detector.dart';
import '../../detection/tflite_engine.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../detection_ui/detection_widgets.dart';

/// Runs the real detector on a picked image and shows boxes + a result list.
class GalleryResultPage extends StatefulWidget {
  const GalleryResultPage({super.key, required this.sourcePath});

  final String sourcePath;

  @override
  State<GalleryResultPage> createState() => _GalleryResultPageState();
}

class _GalleryResultPageState extends State<GalleryResultPage> {
  final Detector _detector = Detector();
  final GlobalKey _shotKey = GlobalKey();

  PreparedImage? _image;
  FrameResult _result = FrameResult.empty;
  bool _loading = true;
  Object? _error;
  int? _selected;
  late String _path = widget.sourcePath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _detector.close();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final settings = AppScope.of(context).settings;
      final tmp = await getTemporaryDirectory();
      final prepared = await TfliteEngine.prepareImage(_path, tmp.path);
      final kind = settings.model.isDetector ? settings.model : ModelKind.ssd;
      await _detector.load(kind);
      final result = await _detector.runImage(prepared.path);
      if (!mounted) return;
      setState(() {
        _image = prepared;
        _result = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _another() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      _path = picked.path;
      await _run();
    } catch (_) {
      if (mounted) {
        AppSnackbar.show(
            context, 'Could not open your gallery. Please try again.',
            error: true);
      }
    }
  }

  Future<void> _share() async {
    try {
      final boundary = _shotKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/scaim_result.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      final names = _result.detections
          .map((d) => '${d.label} ${(d.confidence * 100).round()}%')
          .join(', ');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: _result.detections.isEmpty
            ? 'Scanned with Scaim'
            : 'Found with Scaim: $names',
      ));
    } catch (_) {
      if (mounted) {
        AppSnackbar.show(context, 'Could not share this result.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canShare = !_loading && _error == null && _image != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Result'),
        actions: [
          IconButton(
            tooltip: 'Share result',
            onPressed: canShare ? _share : null,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _buildBody(context)),
            Padding(
              padding: const EdgeInsets.all(AppSpace.m),
              child: Align(
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: AppButton(
                    label: 'Try another image',
                    icon: Icons.photo_library_rounded,
                    onPressed: _loading ? null : _another,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const ResultSkeleton();
    if (_error != null || _image == null) {
      return ErrorState(
        title: 'Could not read this image',
        message:
            'The photo could not be opened or analysed. Try a different image.',
        onAction: _run,
        secondaryLabel: 'Choose another image',
        onSecondary: _another,
      );
    }
    return ResultBody(
      image: _image!,
      result: _result,
      selected: _selected,
      shotKey: _shotKey,
      onSelect: (i) => setState(() => _selected = _selected == i ? null : i),
    );
  }
}

/// The result content: annotated image + list or "nothing found".
class ResultBody extends StatelessWidget {
  const ResultBody({
    super.key,
    required this.image,
    required this.result,
    required this.selected,
    required this.onSelect,
    this.shotKey,
  });

  final PreparedImage image;
  final FrameResult result;
  final int? selected;
  final ValueChanged<int> onSelect;
  final Key? shotKey;

  @override
  Widget build(BuildContext context) {
    final img = image;
    final dets = result.detections;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.m, AppSpace.xs, AppSpace.m, AppSpace.m),
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: Center(
                heightFactor: 1,
                child: ClipRRect(
                  borderRadius: AppRadius.cardBr,
                  child: AspectRatio(
                    aspectRatio: img.width / img.height,
                    child: RepaintBoundary(
                      key: shotKey,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Semantics(
                            label: dets.isEmpty
                                ? 'Your photo. No objects found.'
                                : 'Your photo with ${dets.length} detected objects.',
                            image: true,
                            child: Image.file(File(img.path), fit: BoxFit.fill),
                          ),
                          DetectionOverlay(result: result, selected: selected),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.l),
            if (dets.isEmpty)
              const SizedBox(
                height: 280,
                child: EmptyState(
                  title: 'Nothing found',
                  message:
                      'Scaim looks for 80 everyday things like people, pets, vehicles, furniture and food. Try a clearer photo or a different angle.',
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    dets.length == 1
                        ? '1 object found'
                        : '${dets.length} objects found',
                    style: context.text.titleLarge,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s),
              for (var i = 0; i < dets.length; i++)
                ConfidenceRow(
                  label: dets[i].label,
                  confidence: dets[i].confidence,
                  selected: selected == i,
                  onTap: () => onSelect(i),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class ResultSkeleton extends StatelessWidget {
  const ResultSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Semantics(
          label: 'Analysing image',
          liveRegion: true,
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpace.m),
            children: [
              const Skeleton(height: 280, radius: AppRadius.card),
              const SizedBox(height: AppSpace.l),
              const Skeleton(width: 160, height: 22),
              const SizedBox(height: AppSpace.m),
              for (var i = 0; i < 3; i++) const SkeletonRow(),
              const SizedBox(height: AppSpace.m),
              Center(
                child: Text('Analysing…',
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.appColors.muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
