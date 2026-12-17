import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The EfficientDet-Lite2 class output is the COCO category id minus 1, so the
/// labels file must have 90 lines with "???" exactly at the unused ids.
void main() {
  final labels = File('assets/camera/efficientdet_lite2.txt')
      .readAsLinesSync()
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  test('90 lines, indexed by class output (COCO id - 1)', () {
    expect(labels.length, 90);
    expect(labels[0], 'person');
    expect(labels[16], 'cat'); // COCO id 17
    expect(labels[62], 'couch'); // 63
    expect(labels[74], 'remote'); // 75
    expect(labels[76], 'cell phone'); // 77
    expect(labels[83], 'book'); // 84
    expect(labels[89], 'toothbrush'); // 90
  });

  test('unused COCO ids are placeholders, nothing else is', () {
    const gaps = [12, 26, 29, 30, 45, 66, 68, 69, 71, 83]; // COCO ids
    for (var i = 0; i < labels.length; i++) {
      expect(labels[i] == '???', gaps.contains(i + 1), reason: 'id ${i + 1}');
    }
  });
}
