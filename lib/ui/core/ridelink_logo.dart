import 'package:flutter/material.dart';
import 'theme.dart';

/// Custom vector RideLink helmet emblem matching the brand handoff & reference UI.
class RideLinkLogo extends StatelessWidget {
  const RideLinkLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RideLinkHelmetPainter(),
      ),
    );
  }
}

class _RideLinkHelmetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final orangePaint = Paint()
      ..color = RideLinkTheme.brandOrange
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Outer full-face helmet shell silhouette
    final shell = Path()
      ..moveTo(s * 0.16, s * 0.54)
      ..cubicTo(s * 0.14, s * 0.24, s * 0.36, s * 0.08, s * 0.62, s * 0.10)
      ..cubicTo(s * 0.84, s * 0.12, s * 0.92, s * 0.32, s * 0.88, s * 0.50)
      ..lineTo(s * 0.62, s * 0.44)
      ..cubicTo(s * 0.50, s * 0.42, s * 0.44, s * 0.52, s * 0.48, s * 0.64)
      ..lineTo(s * 0.84, s * 0.72)
      ..cubicTo(s * 0.80, s * 0.84, s * 0.66, s * 0.90, s * 0.44, s * 0.90)
      ..cubicTo(s * 0.24, s * 0.90, s * 0.16, s * 0.74, s * 0.16, s * 0.54)
      ..close();

    canvas.drawPath(shell, orangePaint);

    // Inner chin / headset mic detail arc
    final detailPaint = Paint()
      ..color = RideLinkTheme.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.06
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawArc(
      Rect.fromLTWH(s * 0.28, s * 0.24, s * 0.44, s * 0.44),
      3.4,
      1.6,
      false,
      detailPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
