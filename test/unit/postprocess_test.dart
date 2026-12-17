import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/postprocess.dart';

Detection d(String l, double c, double x, double y, double w, double h) =>
    Detection(l, c, Rect.fromLTWH(x, y, w, h));

void main() {
  group('cleanDetections', () {
    test('weak guesses are hidden', () {
      final out = cleanDetections([d('cup', 0.3, 0, 0, .2, .2), d('cat', 0.8, .5, .5, .3, .3)], .5);
      expect(out.map((e) => e.label), ['cat']);
    });

    test('several objects of one class are all kept (no 1-per-class limit)', () {
      final out = cleanDetections([
        d('cat', 0.75, .0, .1, .45, .8),
        d('cat', 0.66, .5, .0, .5, .5),
        d('remote', 0.6, .0, .0, .1, .1),
        d('remote', 0.55, .8, .8, .1, .1),
      ], .5);
      expect(out.where((e) => e.label == 'cat'), hasLength(2));
      expect(out.where((e) => e.label == 'remote'), hasLength(2));
    });

    test('same label, same object: duplicate removed, stronger kept', () {
      final out = cleanDetections([d('cat', 0.9, .1, .1, .4, .4), d('cat', 0.6, .12, .1, .4, .42)], .5);
      expect(out, hasLength(1));
      expect(out.single.confidence, 0.9);
    });

    test('two labels on the same area: the stronger wins (bed vs couch)', () {
      final out = cleanDetections([d('bed', 0.46 + .1, 0, 0, 1, 1), d('couch', 0.7, 0, .02, 1, .96)], .5);
      expect(out.map((e) => e.label), ['couch']);
    });

    test('a real overlap stays: cat lying on a couch', () {
      final out = cleanDetections([d('couch', 0.8, 0, 0, 1, 1), d('cat', 0.7, .3, .3, .3, .3)], .5);
      expect(out.map((e) => e.label).toSet(), {'couch', 'cat'});
    });

    test('empty and all-weak input gives nothing', () {
      expect(cleanDetections([], .5), isEmpty);
      expect(cleanDetections([d('person', .18, 0, 0, 1, 1), d('airplane', .17, 0, 0, .5, .5)], .5), isEmpty);
    });
  });

  group('tiling', () {
    test('2x2 overlapping tiles cover the whole image', () {
      final t = tileRegions();
      expect(t, hasLength(4));
      expect(t.first, const Rect.fromLTWH(0, 0, .6, .6));
      expect(t.last.right, closeTo(1, 1e-9));
      expect(t.last.bottom, closeTo(1, 1e-9));
    });

    test('tile box maps back to image coordinates', () {
      final tile = tileRegions()[3]; // bottom right: starts at 0.4
      final b = tileBoxToImage(const Rect.fromLTWH(.5, .5, .2, .2), tile)!;
      expect(b.left, closeTo(.4 + .5 * .6, 1e-9));
      expect(b.width, closeTo(.2 * .6, 1e-9));
    });

    test('a box cut by an inner tile edge is dropped, an image edge is fine', () {
      final tile = tileRegions()[3];
      expect(tileBoxToImage(const Rect.fromLTRB(0, .3, .3, .5), tile), isNull); // touches inner left
      expect(tileBoxToImage(const Rect.fromLTRB(.7, .3, 1, .5), tile), isNotNull); // touches image edge
    });

    test('tile hits add small confident objects only, merged with whole-image hits', () {
      final whole = [d('person', .9, .2, .2, .5, .6)];
      final hits = [
        d('cup', .7, .8, .8, .08, .08), // small + sure -> added
        d('cup', .55, .1, .1, .05, .05), // not sure enough for a tile
        d('person', .8, .2, .2, .5, .6), // too big for a tile
        d('cup', .65, .8, .8, .08, .08), // duplicate of the first cup
      ];
      final out = mergeTiled(whole, hits, .5);
      expect(out.map((e) => e.label).toList()..sort(), ['cup', 'person']);
    });
  });

  group('StableTracker', () {
    final cat = d('cat', .8, .2, .2, .4, .4);

    test('shown only after 3 frames in a row', () {
      final t = StableTracker();
      expect(t.update([cat]), isEmpty);
      expect(t.update([cat]), isEmpty);
      expect(t.update([cat]), hasLength(1));
    });

    test('a one-frame flash is never shown', () {
      final t = StableTracker();
      t.update([d('cup', .9, 0, 0, .1, .1)]);
      expect(t.update([]), isEmpty);
      expect(t.update([]), isEmpty);
      expect(t.update([]), isEmpty);
    });

    test('a shown object survives up to 2 missed frames, then goes', () {
      final t = StableTracker();
      for (var i = 0; i < 3; i++) {
        t.update([cat]);
      }
      expect(t.update([]), hasLength(1));
      expect(t.update([]), hasLength(1));
      expect(t.update([]), isEmpty);
    });

    test('two objects of the same label are tracked separately', () {
      final t = StableTracker();
      final a = d('cat', .8, .0, .0, .3, .3), b = d('cat', .7, .6, .6, .3, .3);
      for (var i = 0; i < 2; i++) {
        t.update([a, b]);
      }
      expect(t.update([a, b]), hasLength(2));
    });

    test('a jump to another place is a new object, not confirmed yet', () {
      final t = StableTracker();
      for (var i = 0; i < 3; i++) {
        t.update([cat]);
      }
      final out = t.update([d('cat', .8, .7, .7, .2, .2)]);
      expect(out, hasLength(1)); // the old one is still held (1 miss)
      expect(out.single.box.left, lessThan(.5)); // ...not the jumped box
    });

    test('reset forgets everything', () {
      final t = StableTracker();
      for (var i = 0; i < 3; i++) {
        t.update([cat]);
      }
      t.reset();
      expect(t.update([]), isEmpty);
    });
  });
}
