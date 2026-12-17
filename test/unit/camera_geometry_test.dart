import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/features/camera/camera_geometry.dart';

Detection d(String l, Rect r) => Detection(l, 0.9, r);

void main() {
  group('tapToPreview', () {
    test('preview exactly fits the screen', () {
      final p = tapToPreview(
          const Offset(100, 200), const Size(400, 800), const Size(400, 800));
      expect(p, const Offset(0.25, 0.25));
    });

    test('cover crop: preview wider than screen, centred', () {
      // preview 600x800 on a 400x800 screen: 100 px cut on each side
      final p = tapToPreview(
          const Offset(0, 400), const Size(400, 800), const Size(600, 800));
      expect(p.dx, closeTo(100 / 600, 1e-9));
      expect(p.dy, 0.5);
      final c = tapToPreview(
          const Offset(200, 400), const Size(400, 800), const Size(600, 800));
      expect(c.dx, 0.5);
    });

    test('visible fraction matches the crop', () {
      final v = visibleFraction(const Size(400, 800), const Size(600, 800));
      expect(v.left, closeTo(1 / 6, 1e-9));
      expect(v.width, closeTo(2 / 3, 1e-9));
      expect(v.top, 0);
      expect(v.height, 1);
    });
  });

  group('smallestUnder', () {
    final dets = [
      d('table', const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8)),
      d('cup', const Rect.fromLTWH(0.4, 0.4, 0.1, 0.1)),
      d('bowl', const Rect.fromLTWH(0.35, 0.35, 0.3, 0.3)),
    ];

    test('picks the smallest box under the tap', () {
      expect(smallestUnder(dets, const Offset(0.45, 0.45)), 1);
      expect(smallestUnder(dets, const Offset(0.6, 0.6)), 2);
      expect(smallestUnder(dets, const Offset(0.2, 0.2)), 0);
    });

    test('nothing under the tap', () {
      expect(smallestUnder(dets, const Offset(0.97, 0.97)), isNull);
    });
  });

  group('followSelection', () {
    test('same label with the best overlap', () {
      final dets = [
        d('cup', const Rect.fromLTWH(0.1, 0.1, 0.1, 0.1)),
        d('cup', const Rect.fromLTWH(0.52, 0.52, 0.1, 0.1)),
        d('bowl', const Rect.fromLTWH(0.5, 0.5, 0.1, 0.1)),
      ];
      const last = Rect.fromLTWH(0.5, 0.5, 0.1, 0.1);
      expect(followSelection(dets, 'cup', last), 1);
    });

    test('gone when nothing overlaps', () {
      final dets = [d('cup', const Rect.fromLTWH(0.8, 0.8, 0.1, 0.1))];
      expect(followSelection(dets, 'cup', const Rect.fromLTWH(0, 0, .1, .1)),
          isNull);
    });
  });

  group('cropAround', () {
    test('square in pixels and kept inside the view', () {
      // upright view 3:4 -> a 0.4-wide crop is 0.4*0.75 = 0.3 of the height
      final c = cropAround(const Offset(0.5, 0.5), 0.75);
      expect(c[2], 0.4);
      expect(c[3], closeTo(0.3, 1e-9));
      expect(c[0], closeTo(0.3, 1e-9));
      final edge = cropAround(const Offset(0.99, 0.01), 0.75);
      expect(edge[0] + edge[2], lessThanOrEqualTo(1.0));
      expect(edge[1], 0.0);
    });
  });

  group('zoom', () {
    test('boxes follow the zoom about the centre', () {
      const box = Rect.fromLTWH(0.5, 0.5, 0.1, 0.1);
      final r = rescaleForZoom(box, 1, 2);
      expect(r.left, closeTo(0.5, 1e-9));
      expect(r.width, closeTo(0.2, 1e-9));
      expect(rescaleForZoom(box, 2, 2), box);
    });

    test('presets only offer what the device supports', () {
      expect(zoomPresets(1, 1), isEmpty);
      expect(zoomPresets(1, 1.5), isEmpty);
      expect(zoomPresets(1, 4), [1.0, 2.0]);
      expect(zoomPresets(0.5, 10), [0.5, 1.0, 2.0, 5.0, 10.0]);
    });

    test('labels', () {
      expect(zoomLabel(1), '1×');
      expect(zoomLabel(2.34), '2.3×');
      expect(zoomLabel(10), '10×');
    });
  });
}
