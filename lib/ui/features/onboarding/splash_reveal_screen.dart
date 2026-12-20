import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/alongside_logo.dart';
import '../../core/theme.dart';

/// Screen 00: Branded Alongside helmet reveal animation before routing to Welcome or Home.
class SplashRevealScreen extends StatefulWidget {
  const SplashRevealScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SplashRevealScreen> createState() => _SplashRevealScreenState();
}

class _SplashRevealScreenState extends State<SplashRevealScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AlongsideTheme.midnight,
      body: Center(
        child: FadeTransition(
          opacity: _opacity,
          child: ScaleTransition(
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AlongsideLogo(size: 88),
                const SizedBox(height: 18),
                const Text(
                  'Alongside',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: AlongsideTheme.white,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'One ride. One voice. One connected crew.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF9CA3AF),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
