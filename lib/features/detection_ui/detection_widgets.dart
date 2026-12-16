import 'package:flutter/material.dart';

import '../../detection/detector.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

/// Draws detection boxes + labels (and pose points) over a surface of the
/// size it is given. Boxes are normalised, so the painter must be laid out
/// exactly over the image / preview.
class DetectionPainter extends CustomPainter {
  DetectionPainter({
    required this.result,
    required this.boxColor,
    required this.labelColor,
    required this.labelStyle,
    this.selected,
  });

  final FrameResult result;
  final Color boxColor;
  final Color labelColor;
  final TextStyle labelStyle;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final dets = result.detections;
    for (var i = 0; i < dets.length; i++) {
      final d = dets[i];
      final dim = selected != null && selected != i;
      final box = Paint()
        ..color = boxColor.withValues(alpha: dim ? 0.35 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected == i ? 4.5 : 3;
      final r = Rect.fromLTWH(
        d.box.left * size.width,
        d.box.top * size.height,
        d.box.width * size.width,
        d.box.height * size.height,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), box);

      final tp = TextPainter(
        text: TextSpan(
          text: '${d.label} ${(d.confidence * 100).round()}%',
          style: labelStyle.copyWith(color: labelColor),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: (size.width - 8).clamp(40, 400));
      const padH = 8.0, padV = 3.0;
      final w = tp.width + padH * 2;
      final h = tp.height + padV * 2;
      var left = r.left.clamp(0.0, (size.width - w).clamp(0.0, size.width));
      var top = r.top - h;
      if (top < 0) top = r.top + 2; // inside the box if it touches the top
      final bg = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, w, h), const Radius.circular(6));
      canvas.drawRRect(
          bg, Paint()..color = boxColor.withValues(alpha: dim ? 0.5 : 1));
      tp.paint(canvas, Offset(left + padH, top + padV));
    }

    final dot = Paint()..color = boxColor;
    for (final k in result.keypoints) {
      canvas.drawCircle(
          Offset(k.point.dx * size.width, k.point.dy * size.height), 6, dot);
    }
  }

  @override
  bool shouldRepaint(DetectionPainter old) =>
      old.result != result ||
      old.selected != selected ||
      old.boxColor != boxColor;
}

class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({super.key, required this.result, this.selected});

  final FrameResult result;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SizedBox.expand(
      child: IgnorePointer(
        child: CustomPaint(
          painter: DetectionPainter(
            result: result,
            boxColor: colors.detection,
            labelColor: colors.onDetection,
            labelStyle: context.text.labelMedium!,
            selected: selected,
          ),
        ),
      ),
    );
  }
}

/// One row: label, confidence value and bar.
class ConfidenceRow extends StatelessWidget {
  const ConfidenceRow({
    super.key,
    required this.label,
    required this.confidence,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final double confidence;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (confidence * 100).round();
    final scheme = context.scheme;
    return Semantics(
      label: '$label, $pct percent',
      button: onTap != null,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.controlBr,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinTouch),
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.m, vertical: AppSpace.s + 4),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: AppRadius.controlBr,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: context.appColors.detection,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s + 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall?.copyWith(fontSize: 16),
                    ),
                  ),
                  Text('$pct%', style: context.text.titleSmall),
                ],
              ),
              const SizedBox(height: AppSpace.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: confidence.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: scheme.outlineVariant,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
