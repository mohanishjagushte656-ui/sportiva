import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/athlete.dart';
import '../theme.dart';

/// Circular 0–100 score.
class ScoreRing extends StatelessWidget {
  final int score;
  final double size;
  final String? caption;

  const ScoreRing({super.key, required this.score, this.size = 96, this.caption});

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(score);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(score / 100, color, size * .09),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: TextStyle(
                  fontSize: size * .34,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              if (caption != null) ...[
                SizedBox(height: size * .03),
                Text(caption!, style: TextStyle(color: muted, fontSize: size * .11)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final double stroke;

  _RingPainter(this.fraction, this.color, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final track = Paint()
      ..color = Colors.white.withValues(alpha: .08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction.clamp(0.0, 1.0), false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.fraction != fraction || old.color != color || old.stroke != stroke;
}

/// Where a measured value sits against its target range.
class RangeBar extends StatelessWidget {
  final FormCheck check;

  const RangeBar(this.check, {super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      width: double.infinity,
      child: CustomPaint(painter: _RangePainter(check)),
    );
  }
}

class _RangePainter extends CustomPainter {
  final FormCheck c;

  _RangePainter(this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final span = math.max(c.hi - c.lo, 1.0);
    // Leave room either side of the target, and always keep the value in view.
    var min = c.lo - span * .8;
    var max = c.hi + span * .8;
    min = math.min(min, c.value - span * .1);
    max = math.max(max, c.value + span * .1);
    double x(double v) => ((v - min) / (max - min)).clamp(0.0, 1.0) * size.width;

    const trackY = 9.0;
    const trackH = 8.0;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, trackY, size.width, trackH),
      const Radius.circular(4),
    );
    canvas.drawRRect(track, Paint()..color = Colors.white.withValues(alpha: .08));

    final band = RRect.fromRectAndRadius(
      Rect.fromLTRB(x(c.lo), trackY, x(c.hi), trackY + trackH),
      const Radius.circular(4),
    );
    canvas.drawRRect(band, Paint()..color = green.withValues(alpha: .45));

    final color = checkColor(c);
    final cx = x(c.value).clamp(7.0, size.width - 7.0);
    canvas.drawCircle(Offset(cx, trackY + trackH / 2), 7, Paint()..color = bgColor);
    canvas.drawCircle(Offset(cx, trackY + trackH / 2), 5.5, Paint()..color = color);

    void label(String text, double at) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: faint, fontSize: 9)),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (at - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(dx, trackY + trackH + 3));
    }

    label(c.lo.toStringAsFixed(0), x(c.lo));
    label(c.hi.toStringAsFixed(0), x(c.hi));
  }

  @override
  bool shouldRepaint(covariant _RangePainter old) => old.c != c;
}
