// Builds a grid image of screenshots for quick review.
// dart run tool/contact_sheet.dart <out.png> <cols> <thumbWidth> <file...>
import 'dart:io';

import 'package:image/image.dart' as img;

void main(List<String> args) {
  final out = args[0];
  final cols = int.parse(args[1]);
  final tw = int.parse(args[2]);
  final files = args.sublist(3);
  final thumbs = <img.Image>[];
  for (final f in files) {
    final im = img.decodePng(File(f).readAsBytesSync())!;
    thumbs.add(img.copyResize(im, width: tw, interpolation: img.Interpolation.average));
  }
  final th = thumbs.map((t) => t.height).reduce((a, b) => a > b ? a : b);
  const pad = 10;
  final rows = (thumbs.length / cols).ceil();
  final sheet = img.Image(
      width: cols * (tw + pad) + pad, height: rows * (th + pad) + pad);
  img.fill(sheet, color: img.ColorRgb8(128, 128, 128));
  for (var i = 0; i < thumbs.length; i++) {
    img.compositeImage(sheet, thumbs[i],
        dstX: pad + (i % cols) * (tw + pad), dstY: pad + (i ~/ cols) * (th + pad));
  }
  File(out).writeAsBytesSync(img.encodePng(sheet));
}
