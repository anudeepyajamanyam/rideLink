import 'package:flutter/material.dart';

/// Official Alongside header logo: brand symbol + wordmark.
/// Uses the dark symbol on dark themes and the light symbol on light themes.
class AlongsideHeaderLogo extends StatelessWidget {
  const AlongsideHeaderLogo({
    super.key,
    this.symbolHeight = 22,
    this.fontSize = 17,
    this.showWordmark = true,
  });

  final double symbolHeight;
  final double fontSize;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = isDark
        ? 'assets/brand/alongside_symbol_dark.png'
        : 'assets/brand/alongside_symbol_light.png';
    final textColor = isDark
        ? const Color(0xFFF1ECE2)
        : const Color(0xFF1A1712);

    return Semantics(
      label: 'Alongside',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            asset,
            height: symbolHeight,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Icon(
              Icons.navigation_rounded,
              size: symbolHeight,
              color: const Color(0xFFF55F12),
            ),
          ),
          if (showWordmark) ...[
            const SizedBox(width: 8),
            Text(
              'Alongside',
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: textColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Backwards-compatible wrapper used by Welcome and Home headers.
class AlongsideLogo extends StatelessWidget {
  const AlongsideLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final symbolHeight = (size * 0.56).clamp(20.0, 32.0);
    final fontSize = (size * 0.42).clamp(16.0, 24.0);
    return AlongsideHeaderLogo(
      symbolHeight: symbolHeight,
      fontSize: fontSize,
    );
  }
}
