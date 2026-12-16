// Builds gallery test images from ONE source photo.
// dart run tool/gen_test_images.dart <source.jpg> <outDir>
// (the COCO val2017 #39769 sample, CC BY 2.0, is used locally and not committed)
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

void main(List<String> args) {
  final src = img.decodeJpg(File(args[0]).readAsBytesSync())!;
  final out = Directory(args[1])..createSync(recursive: true);

  void save(String name, img.Image im, {int quality = 92}) {
    File('${out.path}/$name').writeAsBytesSync(img.encodeJpg(im, quality: quality));
    stdout.writeln('$name ${im.width}x${im.height}');
  }

  // Upright landscape original.
  save('cats_landscape.jpg', src);

  // Pixels rotated, EXIF tells viewers how to turn them upright again.
  // orientation 6 = rotate 90 CW to display; so store the image rotated 90 CCW.
  final ccw = img.copyRotate(src, angle: 270);
  ccw.exif.imageIfd.orientation = 6;
  save('cats_exif6.jpg', ccw);
  // orientation 8 = rotate 90 CCW to display; store rotated 90 CW.
  final cw = img.copyRotate(src, angle: 90);
  cw.exif.imageIfd.orientation = 8;
  save('cats_exif8.jpg', cw);
  // orientation 3 = rotate 180.
  final r180 = img.copyRotate(src, angle: 180);
  r180.exif.imageIfd.orientation = 3;
  save('cats_exif3.jpg', r180);

  // A real portrait photo: crop the left part (contains the left cat).
  save('cats_portrait_crop.jpg', img.copyCrop(src, x: 0, y: 0, width: 320, height: 480));

  // Very large (6000x4500).
  save('cats_large.jpg',
      img.copyResize(src, width: 6000, interpolation: img.Interpolation.cubic),
      quality: 85);

  // No objects: smooth gradient. Tiny image. Pure noise.
  final grad = img.Image(width: 800, height: 600);
  for (var y = 0; y < 600; y++) {
    for (var x = 0; x < 800; x++) {
      grad.setPixelRgb(x, y, 40 + x ~/ 5, 90 + y ~/ 6, 140);
    }
  }
  save('no_object_gradient.jpg', grad);
  final tiny = img.Image(width: 64, height: 64);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      tiny.setPixelRgb(x, y, x * 4, y * 4, 128);
    }
  }
  save('tiny_64.jpg', tiny);
  final rnd = math.Random(7);
  final noise = img.Image(width: 640, height: 480);
  for (final p in noise) {
    p.r = rnd.nextInt(256);
    p.g = rnd.nextInt(256);
    p.b = rnd.nextInt(256);
  }
  save('noise.jpg', noise);

  // A file that is not an image at all.
  File('${out.path}/corrupt.jpg').writeAsStringSync('this is not a jpeg');
  stdout.writeln('corrupt.jpg (text)');
}
