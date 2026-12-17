import 'dart:math' as math;
import 'dart:ui';

import '../../detection/detector.dart';

/// Pure helpers for the camera controls (zoom, tap, selection). No Flutter
/// widgets here, so they are unit-tested on the host.

/// Maps a tap in the screen box to normalised (0..1) coordinates of the
/// preview. The preview is drawn with "cover" scaling, so it can be larger
/// than the screen and centred; a tap in the cropped part has no meaning only
/// when it falls outside the preview (never, as cover fills the screen).
Offset tapToPreview(Offset local, Size screen, Size preview) {
  final left = (screen.width - preview.width) / 2;
  final top = (screen.height - preview.height) / 2;
  return Offset(
    ((local.dx - left) / preview.width).clamp(0.0, 1.0),
    ((local.dy - top) / preview.height).clamp(0.0, 1.0),
  );
}

/// The part of the preview that is actually on screen, in normalised
/// preview coordinates.
Rect visibleFraction(Size screen, Size preview,
    {double topInset = 0, double bottomInset = 0}) {
  final fw = math.min(1.0, screen.width / preview.width);
  final fh = math.min(1.0, screen.height / preview.height);
  // Insets (controls at the top, sheet at the bottom) are in screen pixels.
  final top = (1 - fh) / 2 + topInset / preview.height;
  final bottom = (1 - fh) / 2 + fh - bottomInset / preview.height;
  return Rect.fromLTRB((1 - fw) / 2, top, (1 - fw) / 2 + fw, math.max(top, bottom));
}

/// Index of the smallest detection box that contains [p] (with a little
/// slack for fingers), or null.
int? smallestUnder(List<Detection> dets, Offset p, {double slack = 0.01}) {
  int? best;
  var bestArea = double.infinity;
  for (var i = 0; i < dets.length; i++) {
    final b = dets[i].box.inflate(slack);
    if (!b.contains(p)) continue;
    final area = dets[i].box.width * dets[i].box.height;
    if (area < bestArea) {
      bestArea = area;
      best = i;
    }
  }
  return best;
}

double iou(Rect a, Rect b) {
  final i = a.intersect(b);
  if (i.width <= 0 || i.height <= 0) return 0;
  final inter = i.width * i.height;
  final union = a.width * a.height + b.width * b.height - inter;
  return union <= 0 ? 0 : inter / union;
}

/// Finds the object we are following in a new result: same label, best
/// overlap with its last box (>= [minIou]). Returns its index or null.
int? followSelection(List<Detection> dets, String label, Rect last,
    {double minIou = 0.2}) {
  int? best;
  var bestIou = minIou;
  for (var i = 0; i < dets.length; i++) {
    if (dets[i].label != label) continue;
    final v = iou(dets[i].box, last);
    if (v >= bestIou) {
      bestIou = v;
      best = i;
    }
  }
  return best;
}

/// Crop window (left, top, width, height, normalised) around [p] for a
/// second, closer look. [viewAspect] is upright view width / height so the
/// crop is square in pixels. It is shifted to stay inside the view.
List<double> cropAround(Offset p, double viewAspect, {double widthFrac = 0.4}) {
  final w = widthFrac.clamp(0.1, 1.0);
  final h = (w * viewAspect).clamp(0.1, 1.0);
  final l = (p.dx - w / 2).clamp(0.0, 1.0 - w);
  final t = (p.dy - h / 2).clamp(0.0, 1.0 - h);
  return [l, t, w, h];
}

/// Crop around a known box (for following an object found by a crop).
List<double> cropAroundBox(Rect box, double viewAspect) {
  final side = math.max(box.width * 1.8, box.height / viewAspect * 1.8);
  return cropAround(box.center, viewAspect, widthFrac: side.clamp(0.25, 1.0));
}

/// Boxes were detected at zoom [from]; the camera is now at [to]. Zoom is
/// centred, so a box moves/grows about the view centre by to/from.
Rect rescaleForZoom(Rect box, double from, double to) {
  if (from <= 0 || to <= 0 || (to - from).abs() < 0.005) return box;
  final k = (to / from).clamp(0.2, 5.0);
  Offset s(Offset o) => Offset(0.5 + (o.dx - 0.5) * k, 0.5 + (o.dy - 0.5) * k);
  final tl = s(box.topLeft), br = s(box.bottomRight);
  return Rect.fromPoints(tl, br);
}

/// Quick-zoom buttons: 0.5x / 1x / 2x / 5x / 10x, only those the device
/// supports.
List<double> zoomPresets(double min, double max) {
  const all = [0.5, 1.0, 2.0, 5.0, 10.0];
  final out = [for (final z in all) if (z >= min - 0.001 && z <= max + 0.001) z];
  return out.length >= 2 ? out : const [];
}

String zoomLabel(double z) {
  final s = z >= 10 || (z - z.roundToDouble()).abs() < 0.05
      ? z.round().toString()
      : z.toStringAsFixed(1);
  return '$s×';
}
