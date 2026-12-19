import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../detection/detector.dart';
import '../../detection/name_checker.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

/// Where to draw a label for [box] so that it stays inside [visible] and does
/// not cover another label in [taken]. Tries above the box, inside its top,
/// below it and inside its bottom, then slides down the box; if every spot is
/// taken the one that covers the least is used.
Rect placeLabel({
  required Rect box,
  required Size labelSize,
  required Rect visible,
  required List<Rect> taken,
  double topInset = 4,
}) {
  final w = labelSize.width, h = labelSize.height;
  final minL = visible.left + 4;
  final maxL = math.max(minL, visible.right - w - 4);
  final minT = visible.top + topInset;
  final maxT = math.max(minT, visible.bottom - h - 4);
  final left = box.left.clamp(minL, maxL).toDouble();
  Rect at(double top) =>
      Rect.fromLTWH(left, top.clamp(minT, maxT).toDouble(), w, h);

  final candidates = <Rect>[
    at(box.top - h), // above
    at(box.top + 2), // inside, top
    at(box.bottom + 2), // below
    at(box.bottom - h - 2), // inside, bottom
    // then slide down through the box
    for (var y = box.top + 2 + h; y < box.bottom - h; y += h + 2) at(y),
    // and above the previous labels' stack
    for (var k = 2; k <= 4; k++) at(box.top - k * (h + 2)),
  ];
  double overlap(Rect c) {
    var sum = 0.0;
    for (final t in taken) {
      final i = c.intersect(t);
      if (i.width > 0 && i.height > 0) sum += i.width * i.height;
    }
    return sum;
  }

  Rect best = candidates.first;
  var bestCost = double.infinity;
  for (final c in candidates) {
    final cost = overlap(c);
    if (cost == 0) return c;
    if (cost < bestCost) {
      bestCost = cost;
      best = c;
    }
  }
  return best;
}

/// Draws detection boxes + labels over a surface of the
/// size it is given. Boxes are normalised, so the painter must be laid out
/// exactly over the image / preview.
class DetectionPainter extends CustomPainter {
  DetectionPainter({
    required this.result,
    required this.boxColor,
    required this.labelColor,
    required this.labelStyle,
    this.selected,
    this.highlightLabel,
    this.visible,
    this.visibleTopInset = 4,
  });

  final FrameResult result;
  final Color boxColor;
  final Color labelColor;
  final TextStyle labelStyle;
  final int? selected;

  /// Every box with this label is emphasised (gallery: a grouped row is tapped).
  final String? highlightLabel;

  /// Part of the surface that is on screen (labels are kept inside it).
  final Rect? visible;
  final double visibleTopInset;

  @override
  void paint(Canvas canvas, Size size) {
    final dets = result.detections;
    final vis = (visible ?? Offset.zero & size).intersect(Offset.zero & size);
    // Labels already drawn: a new label must not cover them.
    final placed = <Rect>[];
    for (var i = 0; i < dets.length; i++) {
      final d = dets[i];
      final emphasised = selected == i || (highlightLabel != null && d.label == highlightLabel);
      final dim = (selected != null || highlightLabel != null) && !emphasised;
      final box = Paint()
        ..color = boxColor.withValues(alpha: dim ? 0.35 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = emphasised ? 4.5 : 3;
      final r = Rect.fromLTWH(
        d.box.left * size.width,
        d.box.top * size.height,
        d.box.width * size.width,
        d.box.height * size.height,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), box);

      final tp = TextPainter(
        text: TextSpan(
          text: d.label == kNotSure
              ? d.label
              : '${d.label} ${(d.confidence * 100).round()}%',
          style: labelStyle.copyWith(color: labelColor),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: (size.width - 8).clamp(40, 400));
      const padH = 8.0, padV = 3.0;
      final w = tp.width + padH * 2;
      final h = tp.height + padV * 2;
      final spot = placeLabel(
        box: r,
        labelSize: Size(w, h),
        visible: vis,
        topInset: visibleTopInset,
        taken: placed,
      );
      placed.add(spot);
      canvas.drawRRect(RRect.fromRectAndRadius(spot, const Radius.circular(6)),
          Paint()..color = boxColor.withValues(alpha: dim ? 0.5 : 1));
      tp.paint(canvas, Offset(spot.left + padH, spot.top + padV));
    }
  }

  @override
  bool shouldRepaint(DetectionPainter old) =>
      old.result != result ||
      old.selected != selected ||
      old.highlightLabel != highlightLabel ||
      old.visible != visible ||
      old.boxColor != boxColor;
}

class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({
    super.key,
    required this.result,
    this.selected,
    this.highlightLabel,
    this.visibleFraction,
    this.visibleTopInset = 4,
  });

  final FrameResult result;
  final int? selected;
  final String? highlightLabel;

  /// Visible part of the surface in normalised (0..1) coordinates.
  final Rect? visibleFraction;
  final double visibleTopInset;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SizedBox.expand(
      child: IgnorePointer(
        child: LayoutBuilder(builder: (context, box) {
          final f = visibleFraction;
          final vis = f == null
              ? null
              : Rect.fromLTWH(f.left * box.maxWidth, f.top * box.maxHeight,
                  f.width * box.maxWidth, f.height * box.maxHeight);
          return CustomPaint(
            painter: DetectionPainter(
              result: result,
              boxColor: colors.detection,
              labelColor: colors.onDetection,
              labelStyle: context.text.labelMedium!,
              selected: selected,
              highlightLabel: highlightLabel,
              visible: vis,
              visibleTopInset: visibleTopInset,
            ),
          );
        }),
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
    this.detail,
  });

  final String label;
  final double confidence;
  final bool selected;
  final VoidCallback? onTap;

  /// Small line under the label (e.g. the confidence of each copy).
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final pct = (confidence * 100).round();
    final unsure = label.startsWith(kNotSure);
    final scheme = context.scheme;
    return Semantics(
      label: unsure
          ? label
          : detail == null
              ? '$label, $pct percent'
              : '$label, best $pct percent, $detail',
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
                  if (!unsure)
                    Text('$pct%', style: context.text.titleSmall),
                ],
              ),
              if (detail != null) ...[
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Text(detail!,
                      style: context.text.bodySmall
                          ?.copyWith(color: context.appColors.muted)),
                ),
              ],
              const SizedBox(height: AppSpace.s),
              if (!unsure) ClipRRect(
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
