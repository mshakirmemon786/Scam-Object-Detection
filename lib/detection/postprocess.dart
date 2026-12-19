import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'detector.dart';

/// Numbers picked on the dev part of `test_images/` (see `tool/eval/steps.py`,
/// results in PLAN.md section 12). They are not tuned for one image.
class DetectionConfig {
  const DetectionConfig._();

  /// Weakest guess that is shown (SSD MobileNet). Below this the model is wrong
  /// about as often as it is right.
  static const double ssdThreshold = 0.5;

  /// Gallery tiles (small-object pass): a tile hit counts only if it is this
  /// sure and small. Big objects come from the whole-image pass.
  static const double tileScore = 0.6;
  static const double tileMaxArea = 0.10; // of the whole image
  static const double tileFraction = 0.6; // tile side / image side (2x2 tiles)
  static const double tileEdge = 0.02; // box touching an inner tile edge = cut

  /// EfficientDet-Lite2 (picked on the DEV images, see PLAN.md section 13):
  /// camera = no tiling, strict (fewer false boxes, the tracker removes the
  /// rest); gallery = whole image + tiles, balanced.
  static const double edCameraThreshold = 0.45;
  static const double edGalleryThreshold = 0.35;
  static const double edTileScore = 0.45;

  /// Same label, boxes overlap this much -> the same object.
  static const double mergeIou = 0.5;
  static const double mergeIos = 0.85; // intersection / smaller box

  /// Different labels on (nearly) the same area -> keep the stronger one.
  /// 0.7 keeps real overlaps (a cat lying on a couch has a low IoU).
  static const double crossClassIou = 0.7;
}

double iou(Rect a, Rect b) {
  final i = a.intersect(b);
  if (i.width <= 0 || i.height <= 0) return 0;
  final inter = i.width * i.height;
  final union = a.width * a.height + b.width * b.height - inter;
  return union <= 0 ? 0 : inter / union;
}

/// Intersection over the smaller box (1 = one box lies inside the other).
double ios(Rect a, Rect b) {
  final i = a.intersect(b);
  if (i.width <= 0 || i.height <= 0) return 0;
  final smaller = math.min(a.width * a.height, b.width * b.height);
  return smaller <= 0 ? 0 : i.width * i.height / smaller;
}

/// Same-label duplicates removed, strongest first.
List<Detection> mergeDuplicates(List<Detection> dets) {
  final sorted = [...dets]..sort((a, b) => b.confidence.compareTo(a.confidence));
  final keep = <Detection>[];
  for (final d in sorted) {
    final dup = keep.any((k) =>
        k.label == d.label &&
        (iou(k.box, d.box) > DetectionConfig.mergeIou ||
            ios(k.box, d.box) > DetectionConfig.mergeIos));
    if (!dup) keep.add(d);
  }
  return keep;
}

/// Two different labels on the same area (bed / couch): the stronger stays.
List<Detection> resolveLabelConflicts(List<Detection> dets) {
  final sorted = [...dets]..sort((a, b) => b.confidence.compareTo(a.confidence));
  final keep = <Detection>[];
  for (final d in sorted) {
    final clash = keep.any((k) =>
        k.label != d.label && iou(k.box, d.box) >= DetectionConfig.crossClassIou);
    if (!clash) keep.add(d);
  }
  return keep;
}

/// Threshold + duplicates + label conflicts. Used for every model and for the
/// camera (one frame) as well as the gallery.
List<Detection> cleanDetections(List<Detection> dets, double threshold) {
  final strong = [for (final d in dets) if (d.confidence >= threshold) d];
  return resolveLabelConflicts(mergeDuplicates(strong));
}

/// [box] grown by [pad] of its own size on every side, kept inside 0..1.
Rect padBox(Rect box, double pad) => Rect.fromLTRB(
      math.max(0.0, box.left - box.width * pad),
      math.max(0.0, box.top - box.height * pad),
      math.min(1.0, box.right + box.width * pad),
      math.min(1.0, box.bottom + box.height * pad),
    );

// ------------------------------------------------------------------- tiling

/// Normalised tile rectangles (2x2, overlapping) over the whole image.
List<Rect> tileRegions(
    [double fraction = DetectionConfig.tileFraction]) {
  final o = 1 - fraction;
  return [
    for (final y in [0.0, o])
      for (final x in [0.0, o]) Rect.fromLTWH(x, y, fraction, fraction),
  ];
}

/// Maps a box (normalised inside [tile]) to whole-image coordinates. Returns
/// null when the box is cut by an inner tile edge (the object continues in a
/// neighbouring tile and is judged there / in the whole-image pass).
Rect? tileBoxToImage(Rect box, Rect tile) {
  const e = DetectionConfig.tileEdge;
  final cut = (box.left < e && tile.left > 0) ||
      (box.top < e && tile.top > 0) ||
      (box.right > 1 - e && tile.right < 1 - 1e-9) ||
      (box.bottom > 1 - e && tile.bottom < 1 - 1e-9);
  if (cut) return null;
  return Rect.fromLTRB(
    tile.left + box.left * tile.width,
    tile.top + box.top * tile.height,
    tile.left + box.right * tile.width,
    tile.top + box.bottom * tile.height,
  );
}

/// Whole-image hits + small confident tile hits, merged.
List<Detection> mergeTiled(
    List<Detection> whole, List<Detection> tileHits, double threshold,
    {double tileScore = DetectionConfig.tileScore}) {
  final small = [
    for (final d in tileHits)
      if (d.confidence >= tileScore &&
          d.box.width * d.box.height <= DetectionConfig.tileMaxArea)
        d
  ];
  return cleanDetections([...whole, ...small], threshold);
}

// -------------------------------------------------------- camera stability

/// Shows an object only after it was found in [confirmFrames] frames in a row
/// at (about) the same place; keeps it for [maxMisses] missed frames so boxes
/// do not flicker; smooths box and confidence a little.
class StableTracker {
  StableTracker({
    this.confirmFrames = 3,
    this.maxMisses = 2,
    this.matchIou = 0.4,
    this.smoothing = 0.6,
  });

  final int confirmFrames;
  final int maxMisses;
  final double matchIou;

  /// Weight of the newest frame (1 = no smoothing).
  final double smoothing;

  final List<_Track> _tracks = [];

  /// Feed the (already cleaned) detections of one frame; returns what to show.
  List<Detection> update(List<Detection> frame) {
    final order = [...frame]..sort((a, b) => b.confidence.compareTo(a.confidence));
    final matched = <_Track>{};
    for (final d in order) {
      _Track? best;
      var bestIou = matchIou;
      for (final t in _tracks) {
        if (matched.contains(t) || t.label != d.label) continue;
        final v = iou(t.box, d.box);
        if (v >= bestIou) {
          bestIou = v;
          best = t;
        }
      }
      if (best == null) {
        final t = _Track(d.label, d.box, d.confidence);
        _tracks.add(t);
        matched.add(t);
      } else {
        matched.add(best);
        best.hits++;
        best.misses = 0;
        best.box = Rect.lerp(best.box, d.box, smoothing)!;
        best.confidence =
            best.confidence + (d.confidence - best.confidence) * smoothing;
      }
    }
    _tracks.removeWhere((t) {
      if (matched.contains(t)) return false;
      t.misses++;
      // Not yet confirmed: must be seen in consecutive frames, else forget it.
      return t.hits < confirmFrames || t.misses > maxMisses;
    });
    return [
      for (final t in _tracks)
        if (t.hits >= confirmFrames) Detection(t.label, t.confidence, t.box)
    ]..sort((a, b) => b.confidence.compareTo(a.confidence));
  }

  void reset() => _tracks.clear();
}

class _Track {
  _Track(this.label, this.box, this.confidence);
  final String label;
  Rect box;
  double confidence;
  int hits = 1;
  int misses = 0;
}

// ----------------------------------------------------------------- grouping

/// All boxes with the same label, for lists ("cat x2").
class DetectionGroup {
  const DetectionGroup(this.label, this.indices, this.confidences);
  final String label;

  /// Positions in the detection list this group was built from.
  final List<int> indices;
  final List<double> confidences; // strongest first

  int get count => indices.length;
  double get best => confidences.first;

  /// "cat" or "cat ×2".
  String get title => count == 1 ? label : '$label ×$count';

  /// "73% · 60%" for several, null for one.
  String? get detail => count == 1
      ? null
      : confidences.map((c) => '${(c * 100).round()}%').join(' · ');
}

/// Groups by label; groups are ordered by their strongest member.
List<DetectionGroup> groupDetections(List<Detection> dets) {
  final byLabel = <String, List<int>>{};
  for (var i = 0; i < dets.length; i++) {
    byLabel.putIfAbsent(dets[i].label, () => []).add(i);
  }
  final groups = [
    for (final e in byLabel.entries)
      DetectionGroup(
        e.key,
        e.value,
        [for (final i in e.value) dets[i].confidence]..sort((a, b) => b.compareTo(a)),
      )
  ]..sort((a, b) => b.best.compareTo(a.best));
  return groups;
}
