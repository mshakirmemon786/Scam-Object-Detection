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
import '../../detection/name_checker.dart';
import '../../detection/postprocess.dart';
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
      await _detector.load(settings.model,
          threads: settings.threads, xnnpack: settings.xnnpack);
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
          .where((d) => d.label != kNotSure)
          .map((d) => '${d.label} ${(d.confidence * 100).round()}%')
          .join(', ');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: names.isEmpty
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
class ResultBody extends StatefulWidget {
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

  /// Index (in `result.detections`) of the tapped object; its whole group
  /// (every box with that label) is emphasised.
  final int? selected;
  final ValueChanged<int> onSelect;
  final Key? shotKey;

  @override
  State<ResultBody> createState() => _ResultBodyState();
}

class _ResultBodyState extends State<ResultBody> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _moreBelow = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void didUpdateWidget(ResultBody old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _moreBelow.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted || !_scroll.hasClients) return;
    _moreBelow.value = _scroll.position.extentAfter > 24;
  }

  @override
  Widget build(BuildContext context) {
    final img = widget.image;
    final result = widget.result;
    final dets = result.detections;
    final groups = groupDetections(dets);
    final sel = widget.selected;
    final selLabel = sel != null && sel < dets.length ? dets[sel].label : null;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Stack(
          children: [
            Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.m, AppSpace.xs, AppSpace.m, 72),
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
                            key: widget.shotKey,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Semantics(
                                  label: dets.isEmpty
                                      ? 'Your photo. No objects found.'
                                      : 'Your photo with ${dets.length} detected objects.',
                                  image: true,
                                  child: Image.file(File(img.path),
                                      fit: BoxFit.fill),
                                ),
                                DetectionOverlay(
                                    result: result, highlightLabel: selLabel),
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
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpace.xs),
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
                    for (final g in groups)
                      ConfidenceRow(
                        label: g.title,
                        detail: g.label == kNotSure ? null : g.detail,
                        confidence: g.best,
                        selected: selLabel == g.label,
                        onTap: () => widget.onSelect(g.indices.first),
                      ),
                  ],
                ],
              ),
            ),
            // "There is more below": shown while the list can still scroll.
            Positioned(
              left: 0,
              right: 0,
              bottom: AppSpace.s,
              child: ValueListenableBuilder<bool>(
                valueListenable: _moreBelow,
                builder: (context, more, _) => IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: more && dets.isNotEmpty ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.scheme.inverseSurface,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.m, vertical: AppSpace.s),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Scroll for more',
                                  style: context.text.labelMedium?.copyWith(
                                      color: context.scheme.onInverseSurface)),
                              const SizedBox(width: 4),
                              Icon(Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: context.scheme.onInverseSurface),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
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
