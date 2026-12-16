import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// The Scaim mark: a viewfinder with a highlighted target.
/// Original artwork, drawn in code so it follows the theme.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Semantics(
      label: 'Scaim logo',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: BrandMarkPainter(
            background: scheme.primary,
            foreground: scheme.onPrimary,
            accent: context.appColors.detection,
          ),
        ),
      ),
    );
  }
}

class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter({
    required this.background,
    required this.foreground,
    required this.accent,
    this.rounded = true,
  });

  final Color background;
  final Color foreground;
  final Color accent;
  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    if (rounded) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(s * 0.28)),
        Paint()..color = background,
      );
    } else {
      canvas.drawRect(rect, Paint()..color = background);
    }

    final stroke = Paint()
      ..color = foreground
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round;

    final a = s * 0.25; // frame inset
    final b = s * 0.75;
    final c = s * 0.15; // bracket length
    final path = Path()
      ..moveTo(a, a + c)
      ..lineTo(a, a)
      ..lineTo(a + c, a)
      ..moveTo(b - c, a)
      ..lineTo(b, a)
      ..lineTo(b, a + c)
      ..moveTo(b, b - c)
      ..lineTo(b, b)
      ..lineTo(b - c, b)
      ..moveTo(a + c, b)
      ..lineTo(a, b)
      ..lineTo(a, b - c);
    canvas.drawPath(path, stroke);

    canvas.drawCircle(Offset(s / 2, s / 2), s * 0.095, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) =>
      old.background != background ||
      old.foreground != foreground ||
      old.accent != accent ||
      old.rounded != rounded;
}
