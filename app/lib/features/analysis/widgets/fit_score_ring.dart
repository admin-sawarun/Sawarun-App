import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Apple Fitness–style animated circular ring meter for the Fit Score.
///
/// A soft glowing arc sweeps up to the score on a light track, with a bright
/// tip dot at the leading edge and the score counting up in the centre.
class FitScoreRing extends StatefulWidget {
  const FitScoreRing({
    super.key,
    required this.score,
    this.size = 220,
    this.stroke = 18,
  });

  final int score; // 0..100
  final double size;
  final double stroke;

  @override
  State<FitScoreRing> createState() => _FitScoreRingState();
}

class _FitScoreRingState extends State<FitScoreRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _anim = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The meter stays on the brand purple scale (no red/green), deepening as
  /// the score climbs so a glance reads "how good" by colour weight.
  Color _colorFor(double value) {
    if (value < 0.5) return AppColors.primaryLight;
    if (value < 0.75) return AppColors.primary;
    return AppColors.primaryDeep;
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.score / 100;
    final color = _colorFor(target);

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final progress = _anim.value * target;
        final shown = (progress * 100).round();
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Soft brand halo behind the ring for depth.
              Container(
                width: widget.size * 0.82,
                height: widget.size * 0.82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      color.withValues(alpha: 0.14 * _anim.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              CustomPaint(
                size: Size.square(widget.size),
                painter: _RingPainter(
                  progress: progress,
                  stroke: widget.stroke,
                  color: color,
                ),
              ),
              // Centre readout.
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '$shown',
                          style: TextStyle(
                            fontSize: widget.size * 0.30,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            height: 1,
                          ),
                        ),
                        TextSpan(
                          text: ' /100',
                          style: TextStyle(
                            fontSize: widget.size * 0.075,
                            fontWeight: FontWeight.w600,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'FIT SCORE',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 2.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.stroke,
    required this.color,
  });

  final double progress; // 0..1
  final double stroke;
  final Color color;

  static const _start = -math.pi / 2; // 12 o'clock

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress;

    // Track — a soft full ring the arc runs over.
    final track = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);

    if (progress <= 0) return;

    // Glow pass — same arc, blurred, sitting under the crisp arc.
    final glow = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawArc(rect, _start, sweep, false, glow);

    // Progress arc with a gradient that deepens toward the tip.
    final arc = Paint()
      ..shader = SweepGradient(
        startAngle: _start,
        endAngle: _start + 2 * math.pi,
        colors: [
          color.withValues(alpha: 0.55),
          color,
          AppColors.primaryDeep,
        ],
        stops: const [0.0, 0.6, 1.0],
        transform: const GradientRotation(_start),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, sweep, false, arc);

    // Bright tip dot at the leading edge — the Apple-fitness finish.
    final tipAngle = _start + sweep;
    final tip = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    canvas.drawCircle(
      tip,
      stroke / 2,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(tip, stroke / 2 - 2, Paint()..color = AppColors.white);
    canvas.drawCircle(tip, stroke / 2 - 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color;
}
