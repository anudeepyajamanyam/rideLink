import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animated Alongside brand intro (approx. 3.5 s, tap to skip, respects reduced motion).
class SplashRevealScreen extends StatefulWidget {
  const SplashRevealScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SplashRevealScreen> createState() => _SplashRevealScreenState();
}

class _SplashRevealScreenState extends State<SplashRevealScreen>
    with SingleTickerProviderStateMixin {
  static const _bgColor = Color(0xFF15130F);
  late final AnimationController _controller;
  Timer? _holdTimer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _holdTimer = Timer(const Duration(milliseconds: 400), _finish);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduceMotion) {
        _controller.value = 1.0;
        _holdTimer = Timer(const Duration(milliseconds: 300), _finish);
      } else {
        _controller.forward();
      }
    });
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        backgroundColor: _bgColor,
        body: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value * 3.5; // seconds 0..3.5
              final wordOpacity = ((t - 2.0) / 0.9).clamp(0.0, 1.0);
              final letterSpacing =
                  uiLerp(14.0, 1.6, ((t - 2.0) / 0.9).clamp(0.0, 1.0));
              final tagOpacity = ((t - 2.8) / 0.5).clamp(0.0, 1.0);

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 132,
                    height: 132,
                    child: CustomPaint(
                      painter: _AlongsideSymbolPainter(seconds: t),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: wordOpacity,
                    child: Text(
                      'Alongside',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: letterSpacing,
                        color: const Color(0xFFF1ECE2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Opacity(
                    opacity: tagOpacity,
                    child: const Text(
                      'Travel together.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF8D867A),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static double uiLerp(double a, double b, double t) => a + (b - a) * t;
}

class _AlongsideSymbolPainter extends CustomPainter {
  _AlongsideSymbolPainter({required this.seconds});

  final double seconds;

  static const _orange = Color(0xFFF55F12);
  static const _offWhite = Color(0xFFF1ECE2);

  double _seg(double start, double end) =>
      Curves.easeOutCubic.transform(((seconds - start) / (end - start)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200.0;
    canvas.save();
    canvas.scale(s, s);

    // 1. Left stroke: M52 156 L100 52 (0.2s - 0.9s)
    final pLeft = _seg(0.2, 0.9);
    if (pLeft > 0) {
      final paint = Paint()
        ..color = _orange
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        const Offset(52, 156),
        Offset(52 + (100 - 52) * pLeft, 156 + (52 - 156) * pLeft),
        paint,
      );
    }

    // 2. Right stroke: M100 52 L148 156 (0.6s - 1.3s)
    final pRight = _seg(0.6, 1.3);
    if (pRight > 0) {
      final paint = Paint()
        ..color = _offWhite
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        const Offset(100, 52),
        Offset(100 + (148 - 100) * pRight, 52 + (156 - 52) * pRight),
        paint,
      );
    }

    // 3. Dots sliding in from +/-90 (1.3s - 2.1s) + pulse at 2.1s
    final pDots = _seg(1.3, 2.1);
    if (pDots > 0) {
      var pulse = 1.0;
      if (seconds >= 2.1 && seconds <= 2.55) {
        final pt = (seconds - 2.1) / 0.45;
        pulse = 1.0 + 0.22 * math.sin(pt * math.pi);
      }
      final r = 9.0 * pulse;
      final dx = (1.0 - pDots) * 90.0;
      canvas.drawCircle(
        Offset(88 - dx, 118),
        r,
        Paint()..color = _orange.withValues(alpha: pDots),
      );
      canvas.drawCircle(
        Offset(112 + dx, 118),
        r,
        Paint()..color = _offWhite.withValues(alpha: pDots),
      );
    }

    // 4. Signal arcs (2.2s and 2.45s, 0.5s each)
    final arcPaint = Paint()
      ..color = _orange
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final pArc1 = _seg(2.2, 2.7);
    if (pArc1 > 0) {
      final rect1 = Rect.fromCircle(center: const Offset(100, 52), radius: 20);
      final start = -math.pi / 2 - 0.7;
      final sweep = 1.4 * pArc1;
      canvas.drawArc(rect1, start, sweep, false, arcPaint);
    }

    final pArc2 = _seg(2.45, 2.95);
    if (pArc2 > 0) {
      final rect2 = Rect.fromCircle(center: const Offset(100, 52), radius: 34);
      final start = -math.pi / 2 - 0.7;
      final sweep = 1.4 * pArc2;
      canvas.drawArc(rect2, start, sweep, false, arcPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AlongsideSymbolPainter oldDelegate) =>
      oldDelegate.seconds != seconds;
}
