import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Accessible circular gauge rendering a 0-100 AccessAudit score.
class ScoreGauge extends StatelessWidget {
  final int? score;
  final double size;

  const ScoreGauge({super.key, required this.score, this.size = 132});

  String _label(int? s) {
    if (s == null) return 'Not Scored';
    if (s >= 85) return 'Strong';
    if (s >= 65) return 'Needs Work';
    if (s >= 45) return 'Poor';
    return 'Critical';
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = AppColors.scoreColor(score, dark: dark);
    final trackColor =
        dark ? AppColors.darkBorder : const Color(0xFFE2E8F0);
    final value = score == null ? 0.0 : (score!.clamp(0, 100) / 100.0);

    return Semantics(
      label: score == null
          ? 'Accessibility score unavailable'
          : 'Accessibility score $score out of 100, ${_label(score)}',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ScoreArcPainter(
            progress: value,
            color: color,
            trackColor: trackColor,
            strokeWidth: size * 0.09,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  score == null ? '—' : '$score',
                  style: TextStyle(
                    fontSize: size * 0.28,
                    fontWeight: FontWeight.w800,
                    color: color,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _label(score),
                  style: TextStyle(
                    fontSize: size * 0.095,
                    fontWeight: FontWeight.w600,
                    color: dark
                        ? AppColors.darkMutedText
                        : AppColors.lightMutedText,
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

class _ScoreArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  _ScoreArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
          rect, -math.pi / 2, math.pi * 2 * progress, false, progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreArcPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
