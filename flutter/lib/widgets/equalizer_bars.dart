// equalizer_bars.dart
// Port of EqualizerBars.kt
// Animated bouncing equalizer bars shown when a track is actively playing

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class EqualizerBars extends StatefulWidget {
  final bool isPlaying;
  final int barCount;
  final double barWidth;
  final double maxHeight;
  final Color activeColor;

  const EqualizerBars({
    super.key,
    required this.isPlaying,
    this.barCount = 4,
    this.barWidth = 3.0,
    this.maxHeight = 16.0,
    this.activeColor = AppTheme.primary,
  });

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [400, 520, 350, 460];
  static const _ranges = [
    [0.2, 0.95],
    [0.8, 0.3],
    [0.35, 1.0],
    [0.9, 0.4],
  ];

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(4, (i) {
      final ctrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: _durations[i]),
      );
      if (widget.isPlaying) {
        ctrl.repeat(reverse: true);
      }
      return ctrl;
    });

    _animations = List.generate(4, (i) {
      final range = _ranges[i];
      return Tween<double>(begin: range[0], end: range[1]).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });
  }

  @override
  void didUpdateWidget(covariant EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        for (final c in _controllers) {
          c.repeat(reverse: true);
        }
      } else {
        for (final c in _controllers) {
          c.stop();
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.barCount.clamp(1, 4);
    const spacing = 2.0;
    final totalWidth = (widget.barWidth * count) + (spacing * (count - 1));

    return AnimatedBuilder(
      animation: Listenable.merge(_controllers),
      builder: (context, _) {
        return SizedBox(
          width: totalWidth,
          height: widget.maxHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(count, (i) {
              final fraction = widget.isPlaying
                  ? _animations[i % 4].value.clamp(0.15, 1.0)
                  : 0.25;
              final barHeight = (widget.maxHeight * fraction).clamp(4.0, widget.maxHeight);

              return Container(
                width: widget.barWidth,
                height: barHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.activeColor, AppTheme.secondary],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
