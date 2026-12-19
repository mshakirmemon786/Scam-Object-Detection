import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/detection/detector.dart';
import 'package:scaim_project/detection/name_checker.dart';

final labels = File('assets/camera/mobilenet_v1_1.0_224.txt')
    .readAsLinesSync()
    .map((e) => e.trim())
    .toList();

/// MobileNet answer with the given shares; the rest is left unassigned.
Guess guess(Map<String, double> shares) {
  final probs = List<double>.filled(labels.length, 0);
  shares.forEach((name, p) => probs[labels.indexOf(name)] = p);
  return Guess(labels, probs);
}

Detection det(String label, double conf) =>
    Detection(label, conf, const Rect.fromLTWH(0.1, 0.1, 0.5, 0.5));

void main() {
  test('every MobileNet name used by the rules exists in its label file', () {
    final used = [
      for (final v in householdNames.values) ...v,
      for (final v in sameThing.values) ...v,
      for (final v in sameAnimal.values)
        for (final r in v) ...r,
    ];
    expect([for (final n in used) if (!labels.contains(n)) n], isEmpty);
  });

  test('both say the same: the detector name stays', () {
    final d = det('clock', 0.5);
    expect(checkName(d, guess({'wall clock': 0.8})), same(d));
  });

  test('sure about a thing the detector does not know: short clean name', () {
    final fan = checkName(det('clock', 0.73), guess({'electric fan': 0.95}));
    expect(fan.label, 'fan');
    expect(fan.confidence, closeTo(0.95, 1e-9));
    // printer + photocopier count together
    final printer = checkName(det('cell phone', 0.62),
        guess({'printer': 0.45, 'photocopier': 0.2}));
    expect(printer.label, 'printer');
  });

  test('no agreement, weak guess and unsure MobileNet: Not sure', () {
    expect(
        checkName(det('toothbrush', 0.39), guess({'pick': 0.9})).label,
        kNotSure);
  });

  test('no agreement but a firm detector guess is kept', () {
    final d = det('vase', 0.6);
    expect(checkName(d, guess({'pick': 0.3})), same(d));
  });

  test('a person is never renamed (no "hand", no objects)', () {
    final d = det('person', 0.36);
    expect(checkName(d, guess({'electric fan': 0.99})), same(d));
    expect(householdNames.keys, isNot(contains('hand')));
  });

  test('animals agree through their ImageNet ranges', () {
    final d = det('dog', 0.36);
    expect(checkName(d, guess({'beagle': 0.7})), same(d));
  });
}
