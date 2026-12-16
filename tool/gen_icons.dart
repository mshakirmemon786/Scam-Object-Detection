// Generates the original Scaim icon + splash artwork (no external assets).
// Run: dart run tool/gen_icons.dart
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

void drawMark(
  img.Image im, {
  required double frameHalf, // half width of the viewfinder frame, in px
  required img.Color fg,
  required img.Color accent,
}) {
  final cx = im.width / 2, cy = im.height / 2;
  final w = frameHalf * 2;
  final stroke = w * 0.15;
  final len = w * 0.3;
  final a = cx - frameHalf, b = cx + frameHalf;
  final t = cy - frameHalf, d = cy + frameHalf;

  void line(double x1, double y1, double x2, double y2) {
    img.drawLine(im,
        x1: x1.round(), y1: y1.round(), x2: x2.round(), y2: y2.round(),
        color: fg, thickness: stroke, antialias: true);
    for (final p in [(x1, y1), (x2, y2)]) {
      img.fillCircle(im,
          x: p.$1.round(), y: p.$2.round(), radius: (stroke / 2).round(), color: fg, antialias: true);
    }
  }

  line(a, t + len, a, t);
  line(a, t, a + len, t);
  line(b - len, t, b, t);
  line(b, t, b, t + len);
  line(b, d - len, b, d);
  line(b, d, b - len, d);
  line(a + len, d, a, d);
  line(a, d, a, d - len);
  img.fillCircle(im,
      x: cx.round(), y: cy.round(), radius: (w * 0.19).round(), color: accent, antialias: true);
}

img.Image render({
  required int size,
  required img.Color? bg,
  required double radiusFraction,
  required double frameFraction,
  required img.Color fg,
  required img.Color accent,
}) {
  const ss = 2; // supersample
  final big = img.Image(width: size * ss, height: size * ss, numChannels: 4);
  img.fill(big, color: img.ColorRgba8(0, 0, 0, 0));
  if (bg != null) {
    img.fillRect(big,
        x1: 0, y1: 0, x2: big.width - 1, y2: big.height - 1,
        color: bg, radius: big.width * radiusFraction);
  }
  drawMark(big, frameHalf: big.width * frameFraction, fg: fg, accent: accent);
  return img.copyResize(big,
      width: size, height: size, interpolation: img.Interpolation.average);
}

void save(String path, img.Image im) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(im));
  stdout.writeln('wrote $path');
}

void main() {
  final green = img.ColorRgba8(0x0B, 0x6B, 0x57, 255);
  final mint = img.ColorRgba8(0x5F, 0xD3, 0xB5, 255);
  final white = img.ColorRgba8(255, 255, 255, 255);
  final deep = img.ColorRgba8(0x00, 0x38, 0x2C, 255);
  final amber = img.ColorRgba8(0xFF, 0xB0, 0x2E, 255);

  // Legacy / store icon (full artwork, rounded square).
  save('assets/icon/app_icon.png',
      render(size: 1024, bg: green, radiusFraction: 0.0, frameFraction: 0.25, fg: white, accent: amber));
  // Adaptive foreground: transparent, content inside the 66% safe zone.
  save('assets/icon/app_icon_foreground.png',
      render(size: 1024, bg: null, radiusFraction: 0, frameFraction: 0.16, fg: white, accent: amber));
  // Native splash logos (rounded mark on transparent).
  save('assets/icon/splash_logo.png',
      render(size: 768, bg: green, radiusFraction: 0.28, frameFraction: 0.25, fg: white, accent: amber));
  save('assets/icon/splash_logo_dark.png',
      render(size: 768, bg: mint, radiusFraction: 0.28, frameFraction: 0.25, fg: deep, accent: amber));
  // Android 12 splash icons are masked by a circle: keep the mark small.
  for (final v in [('', green, white), ('_dark', mint, deep)]) {
    final inner = render(size: 440, bg: v.$2, radiusFraction: 0.28, frameFraction: 0.25, fg: v.$3, accent: amber);
    final canvas = img.Image(width: 768, height: 768, numChannels: 4);
    img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));
    img.compositeImage(canvas, inner, dstX: 164, dstY: 164);
    save('assets/icon/splash_a12${v.$1}.png', canvas);
  }
  math.max(1, 1);
}
