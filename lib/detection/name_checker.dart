/// Second opinion on a detector box from MobileNet (ImageNet, 1000 names).
/// Pure logic: no model and no Flutter here, so it is unit-tested directly.
/// Numbers were picked on the DEV part of `test_images/` (see PLAN.md 14).
library;

import 'detector.dart';

const String kNotSure = 'Not sure';

class NameRules {
  const NameRules._();

  /// Share of MobileNet's probability that counts as "it agrees".
  static const double agree = 0.01;

  /// MobileNet must be at least this sure to replace the detector's name.
  static const double rename = 0.5;

  /// Without agreement, a detector guess below this becomes "Not sure".
  static const double keep = 0.40;

  /// Extra room around the box before it is cropped for MobileNet.
  static const double cropPad = 0.1;
}

/// Household things the detector cannot name: shown name -> MobileNet labels.
const Map<String, List<String>> householdNames = {
  'printer': ['printer', 'photocopier'],
  'fan': ['electric fan'],
  'projector': ['projector'],
  'speaker': ['loudspeaker'],
  'modem': ['modem'],
  'radio': ['radio'],
  'camera': ['reflex camera', 'Polaroid camera'],
  'lamp': ['table lamp', 'lampshade'],
  'washing machine': ['washer'],
  'vacuum cleaner': ['vacuum'],
  'iron': ['iron'],
  'heater': ['space heater'],
  'sewing machine': ['sewing machine'],
  'padlock': ['padlock', 'combination lock'],
  'sunglasses': ['sunglasses', 'sunglass'],
  'watch': ['digital watch'],
  'pen': ['ballpoint', 'fountain pen', 'quill'],
  'wallet': ['wallet'],
  'wardrobe': ['wardrobe'],
  'pillow': ['pillow'],
  'bucket': ['bucket'],
  'broom': ['broom'],
  'hammer': ['hammer'],
  'screwdriver': ['screwdriver'],
  'drill': ['power drill'],
  'guitar': ['acoustic guitar', 'electric guitar'],
  'piano': ['upright', 'grand piano'],
  'shoe': ['running shoe', 'Loafer', 'sandal', 'clog'],
  'helmet': ['crash helmet', 'football helmet'],
  'file cabinet': ['file'],
  'light switch': ['switch'],
  'binoculars': ['binoculars'],
  'water jug': ['water jug'],
};

/// Detector class -> MobileNet labels that mean the same thing.
const Map<String, List<String>> sameThing = {
  'tv': ['television', 'monitor', 'screen', 'home theater', 'entertainment center', 'desktop computer'],
  'laptop': ['laptop', 'notebook'],
  'cell phone': ['cellular telephone', 'iPod', 'hand-held computer', 'dial telephone', 'pay-phone'],
  'couch': ['studio couch'],
  'cup': ['cup', 'coffee mug', 'measuring cup'],
  'clock': ['analog clock', 'digital clock', 'wall clock'],
  'remote': ['remote control'],
  'keyboard': ['computer keyboard', 'space bar', 'typewriter keyboard'],
  'mouse': ['mouse'],
  'chair': ['folding chair', 'rocking chair', 'barber chair', 'throne'],
  'dining table': ['dining table', 'desk', 'restaurant'],
  'bed': ['four-poster', 'quilt', 'studio couch'],
  'vase': ['vase', 'pot'],
  'potted plant': ['pot', 'vase', 'greenhouse'],
  'bottle': ['water bottle', 'beer bottle', 'wine bottle', 'pop bottle', 'pill bottle'],
  'wine glass': ['wine bottle', 'goblet', 'red wine', 'beer glass'],
  'bowl': ['mixing bowl', 'soup bowl'],
  'spoon': ['wooden spoon', 'ladle', 'spatula'],
  'knife': ['cleaver', 'letter opener'],
  'book': ['book jacket', 'comic book', 'bookcase', 'bookshop', 'library', 'binder'],
  'refrigerator': ['refrigerator'],
  'microwave': ['microwave'],
  'oven': ['Dutch oven', 'stove'],
  'toaster': ['toaster'],
  'sink': ['washbasin'],
  'toilet': ['toilet seat'],
  'backpack': ['backpack'],
  'umbrella': ['umbrella'],
  'handbag': ['purse', 'mailbag'],
  'tie': ['Windsor tie', 'bow tie', 'bolo tie'],
  'suitcase': ['mailbag'],
  'bicycle': ['mountain bike', 'bicycle-built-for-two', 'tricycle'],
  'motorcycle': ['moped', 'motor scooter', 'disk brake', 'crash helmet'],
  'car': ['sports car', 'convertible', 'minivan', 'beach wagon', 'cab', 'limousine', 'jeep', 'racer', 'car wheel', 'grille', 'pickup'],
  'bus': ['school bus', 'trolleybus', 'minibus'],
  'truck': ['trailer truck', 'garbage truck', 'moving van', 'pickup', 'tow truck', 'fire engine'],
  'train': ['electric locomotive', 'steam locomotive', 'bullet train', 'passenger car', 'freight car'],
  'airplane': ['airliner', 'warplane', 'wing'],
  'boat': ['speedboat', 'canoe', 'catamaran', 'trimaran', 'yawl', 'schooner', 'lifeboat', 'fireboat', 'gondola', 'container ship', 'liner'],
  'traffic light': ['traffic light'],
  'parking meter': ['parking meter'],
  'stop sign': ['street sign'],
  'bench': ['park bench'],
  'horse': ['sorrel'],
  'sheep': ['ram', 'bighorn'],
  'cow': ['ox'],
  'elephant': ['tusker', 'Indian elephant', 'African elephant'],
  'bear': ['brown bear', 'American black bear', 'ice bear', 'sloth bear'],
  'zebra': ['zebra'],
  'banana': ['banana'],
  'apple': ['Granny Smith'],
  'orange': ['orange', 'lemon'],
  'broccoli': ['broccoli'],
  'pizza': ['pizza'],
  'hot dog': ['hotdog'],
  'sandwich': ['cheeseburger', 'bagel'],
  'donut': ['bagel'],
  'teddy bear': ['teddy'],
  'sports ball': ['soccer ball', 'basketball', 'tennis ball', 'volleyball', 'baseball', 'rugby ball', 'golf ball', 'ping-pong ball', 'croquet ball'],
  'baseball bat': ['baseball'],
  'tennis racket': ['racket'],
  'skis': ['ski'],
  'snowboard': ['ski'],
  'hair drier': ['hand blower'],
};

/// Animals cover long runs of the ImageNet list: (first label, last label).
const Map<String, List<List<String>>> sameAnimal = {
  'bird': [['cock', 'jacamar'], ['toucan', 'goose'], ['white stork', 'albatross']],
  'cat': [['tabby', 'Egyptian cat']],
  'dog': [['Chihuahua', 'Mexican hairless']],
};

/// MobileNet's answer for one crop: probability per entry of [labels].
class Guess {
  const Guess(this.labels, this.probs);
  final List<String> labels;
  final List<double> probs;

  double sum(Iterable<String> names) {
    final wanted = names.toSet();
    var total = 0.0;
    for (var i = 0; i < probs.length && i < labels.length; i++) {
      if (wanted.contains(labels[i])) total += probs[i];
    }
    return total;
  }

  String get top {
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    return best < labels.length ? labels[best] : '';
  }

  /// Every label that means the same as the detector class [name].
  List<String> meanings(String name) => [
        ...?sameThing[name],
        for (final r in sameAnimal[name] ?? const <List<String>>[])
          if (labels.contains(r.first) && labels.contains(r.last))
            ...labels.sublist(
                labels.indexOf(r.first), labels.indexOf(r.last) + 1),
      ];

  /// Best household thing and how sure MobileNet is about it.
  (String, double) household() {
    var name = '';
    var best = 0.0;
    for (final e in householdNames.entries) {
      final v = sum(e.value);
      if (v > best) {
        best = v;
        name = e.key;
      }
    }
    return (name, best);
  }
}

/// The name to show for [d], given MobileNet's [guess] for its box.
/// A person stays a person (MobileNet has no such class, and body parts are
/// never guessed).
Detection checkName(Detection d, Guess guess) {
  if (d.label == 'person') return d;
  final meanings = guess.meanings(d.label);
  if (meanings.contains(guess.top)) return d;
  final (name, sure) = guess.household();
  if (sure >= NameRules.rename) return Detection(name, sure, d.box);
  if (guess.sum(meanings) >= NameRules.agree || d.confidence >= NameRules.keep) {
    return d;
  }
  return Detection(kNotSure, d.confidence, d.box);
}
