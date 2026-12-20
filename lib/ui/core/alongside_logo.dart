import 'package:flutter/material.dart';
import 'theme.dart';

/// Plain text wordmark placeholder for Alongside (group travel for bikes, cars,
/// buses, walks, and any shared trip).
class AlongsideLogo extends StatelessWidget {
  const AlongsideLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final fontSize = (size * 0.52).clamp(16.0, 40.0);
    return Text(
      'Alongside',
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: AlongsideTheme.brandOrange,
      ),
    );
  }
}
