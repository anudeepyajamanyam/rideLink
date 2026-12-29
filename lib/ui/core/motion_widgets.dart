import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/services/network_resilience_service.dart';
import 'theme.dart';

/// Subtle spring-scale feedback wrapper for tactile press feel.
class TactileScale extends StatefulWidget {
  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.pressedScale = 0.96,
    this.enableHaptics = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;
  final VoidCallback? onTapCancel;
  final double pressedScale;
  final bool enableHaptics;

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        _setPressed(true);
        if (widget.enableHaptics) HapticFeedback.selectionClick();
        widget.onTapDown?.call();
      },
      onTapUp: (_) {
        _setPressed(false);
        widget.onTapUp?.call();
        widget.onTap?.call();
      },
      onTapCancel: () {
        _setPressed(false);
        widget.onTapCancel?.call();
      },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Smooth staggered fade + slight upward slide entrance for list cards.
class SmoothReveal extends StatefulWidget {
  const SmoothReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 12,
  });

  final Widget child;
  final Duration delay;
  final double offsetY;

  @override
  State<SmoothReveal> createState() => _SmoothRevealState();
}

class _SmoothRevealState extends State<SmoothReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _opacity = Tween<double>(begin: 0, end: 1).animate(curved);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100),
      end: Offset.zero,
    ).animate(curved);

    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Soft warm halo ring behind the burnt-orange Hold to Talk orb.
class BreathingVoiceRing extends StatefulWidget {
  const BreathingVoiceRing({
    super.key,
    required this.isActive,
    required this.isSpeaking,
    required this.color,
    required this.child,
  });

  final bool isActive;
  final bool isSpeaking;
  final Color color;
  final Widget child;

  @override
  State<BreathingVoiceRing> createState() => _BreathingVoiceRingState();
}

class _BreathingVoiceRingState extends State<BreathingVoiceRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant BreathingVoiceRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.isSpeaking != widget.isSpeaking) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.isSpeaking || widget.isActive) {
      _ctrl.duration = Duration(milliseconds: widget.isSpeaking ? 950 : 2200);
      _ctrl.repeat(reverse: true);
    } else {
      _ctrl.stop();
      _ctrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SizedBox(
      width: 224,
      height: 224,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final pulse = reduceMotion ? 0.0 : _ctrl.value;
          final haloSize = widget.isSpeaking
              ? 206 + (pulse * 18)
              : (widget.isActive ? 202 + (pulse * 10) : 204.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: haloSize,
                height: haloSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      widget.color.withValues(alpha: widget.isSpeaking ? 0.34 : 0.24),
                      widget.color.withValues(alpha: widget.isSpeaking ? 0.14 : 0.08),
                    ],
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Compact animated 4-bar equalizer shown when a rider is speaking.
class SpeakingBars extends StatefulWidget {
  const SpeakingBars({
    super.key,
    required this.isActive,
    this.color = AlongsideTheme.accentGreen,
  });

  final bool isActive;
  final Color color;

  @override
  State<SpeakingBars> createState() => _SpeakingBarsState();
}

class _SpeakingBarsState extends State<SpeakingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isActive) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant SpeakingBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.isActive && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) {
      return const SizedBox(width: 20, height: 16);
    }
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(5, (i) {
            final t = reduceMotion ? 0.25 : _ctrl.value;
            final wave = math.sin((t * math.pi * 2) + (i * 1.1));
            final h = 6 + ((wave + 1) / 2) * 14;
            return Container(
              width: 3,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.4),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Clean mint/amber status pill showing live network mode (`● Strong`, `● Low-BW`, `● Mesh`).
class SignalPill extends StatelessWidget {
  const SignalPill({
    super.key,
    required this.quality,
    required this.bitrateKbps,
    this.onTap,
  });

  final SignalQuality quality;
  final int bitrateKbps;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, label) = switch (quality) {
      SignalQuality.strong => (
          AlongsideTheme.accentGreen,
          AlongsideTheme.accentGreenSoft,
          'Strong',
        ),
      SignalQuality.moderate => (
          AlongsideTheme.accentGreen,
          AlongsideTheme.accentGreenSoft,
          'Fair',
        ),
      SignalQuality.weak => (
          const Color(0xFF92400E),
          const Color(0xFFFEF3C7),
          'Low-BW',
        ),
      SignalQuality.offline => (
          AlongsideTheme.accentAmber,
          AlongsideTheme.accentSoft,
          'Mesh',
        ),
    };

    return TactileScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White floating pill bottom navigation bar with solid burnt-orange active pill.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = [
    (icon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.mic_rounded, label: 'Intercom'),
    (icon: Icons.map_rounded, label: 'Map'),
    (icon: Icons.receipt_long_rounded, label: 'Expenses'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(36),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1617181C),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth / _items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: selectedIndex * itemWidth,
                    top: 0,
                    bottom: 0,
                    width: itemWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AlongsideTheme.accentAmber,
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(_items.length, (i) {
                      final active = i == selectedIndex;
                      final item = _items[i];
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onSelected(i);
                          },
                          child: SizedBox.expand(
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight:
                                      active ? FontWeight.w700 : FontWeight.w600,
                                  color: active
                                      ? Colors.white
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      item.icon,
                                      size: 18,
                                      color: active
                                          ? Colors.white
                                          : Theme.of(context).colorScheme.onSurface,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        item.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
