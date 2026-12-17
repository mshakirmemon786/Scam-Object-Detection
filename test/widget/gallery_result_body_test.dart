import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/postprocess.dart';
import 'package:scaim_project/detection/tflite_engine.dart';
import 'package:scaim_project/features/detection_ui/detection_widgets.dart';
import 'package:scaim_project/features/gallery/gallery_result_page.dart';

import '../helpers/test_app.dart';

Detection d(String l, double c, double x, double y, double w, double h) =>
    Detection(l, c, Rect.fromLTWH(x, y, w, h));

PreparedImage photo() {
  final f = File('${fixtureDir().path}/result_body.jpg');
  f.writeAsBytesSync(img.encodeJpg(img.Image(width: 64, height: 48), quality: 80));
  return PreparedImage(f.path, 64, 48);
}

void main() {
  test('groupDetections: same label together, strongest group first', () {
    final g = groupDetections([
      d('cat', .6, 0, 0, .1, .1),
      d('remote', .9, .5, .5, .1, .1),
      d('cat', .8, .2, .2, .1, .1),
    ]);
    expect(g.map((e) => e.title), ['remote', 'cat ×2']);
    expect(g[1].indices, [0, 2]);
    expect(g[1].detail, '80% · 60%');
    expect(g[0].detail, isNull);
  });

  test('placeLabel: labels of boxes at the same spot do not overlap', () {
    const vis = Rect.fromLTWH(0, 0, 400, 300);
    final taken = <Rect>[];
    const box = Rect.fromLTWH(100, 100, 150, 120);
    for (var i = 0; i < 4; i++) {
      final r = placeLabel(
          box: box, labelSize: const Size(90, 24), visible: vis, taken: taken);
      expect(vis.contains(r.topLeft) && vis.contains(r.bottomRight), isTrue);
      for (final t in taken) {
        expect(r.overlaps(t), isFalse, reason: 'label $i overlaps an earlier one');
      }
      taken.add(r);
    }
  });

  testWidgets('same objects are grouped ("cat ×2") and tapping selects the group',
      (t) async {
    await setDevice(t, Devices.normal);
    int? tapped;
    await t.pumpWidget(TestApp(
      home: Scaffold(
        body: ResultBody(
          image: photo(),
          result: FrameResult(detections: [
            d('cat', .75, .0, .1, .45, .8),
            d('cat', .6, .5, .05, .45, .7),
            d('remote', .66, .1, .7, .1, .06),
          ]),
          selected: null,
          onSelect: (i) => tapped = i,
        ),
      ),
    ));
    await t.pump();
    expect(find.text('cat ×2'), findsOneWidget);
    expect(find.text('remote'), findsOneWidget);
    expect(find.text('3 objects found'), findsOneWidget);
    await t.tap(find.text('cat ×2'));
    expect(tapped, 0);
  });

  testWidgets('a long list shows a scroll hint that goes away at the end',
      (t) async {
    await setDevice(t, Devices.small);
    final many = [
      for (var i = 0; i < 12; i++)
        d('object$i', .9 - i * .01, (i % 4) * .2, (i ~/ 4) * .3, .15, .15)
    ];
    await t.pumpWidget(TestApp(
      home: Scaffold(
        body: ResultBody(
            image: photo(),
            result: FrameResult(detections: many),
            selected: null,
            onSelect: (_) {}),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    double hintOpacity() => t
        .widget<AnimatedOpacity>(find
            .ancestor(of: find.text('Scroll for more'), matching: find.byType(AnimatedOpacity))
            .first)
        .opacity;
    expect(hintOpacity(), 1);
    expect(find.byType(Scrollbar), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -3000));
    await t.pump(const Duration(milliseconds: 400));
    expect(hintOpacity(), 0);
  });

  testWidgets('no detections: "Nothing found", no scroll hint', (t) async {
    await setDevice(t, Devices.normal);
    await t.pumpWidget(TestApp(
      home: Scaffold(
        body: ResultBody(
            image: photo(), result: FrameResult.empty, selected: null, onSelect: (_) {}),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Nothing found'), findsOneWidget);
    expect(find.byType(ConfidenceRow), findsNothing);
  });
}
