import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../logic/projection.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../theme.dart';

/// Results over time, the goal line, and the projected path to the goal.
class ProgressChart extends StatelessWidget {
  final List<ResultEntry> results;
  final Discipline discipline;
  final double goal;
  final Projection projection;
  final double height;

  /// Hide axis labels and the projection for small previews.
  final bool compact;
  final DateTime? now;

  const ProgressChart({
    super.key,
    required this.results,
    required this.discipline,
    required this.goal,
    required this.projection,
    this.height = 220,
    this.compact = false,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ChartPainter(
          results: results,
          d: discipline,
          goal: goal,
          p: projection,
          compact: compact,
          now: now ?? DateTime.now(),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<ResultEntry> results;
  final Discipline d;
  final double goal;
  final Projection p;
  final bool compact;
  final DateTime now;

  _ChartPainter({
    required this.results,
    required this.d,
    required this.goal,
    required this.p,
    required this.compact,
    required this.now,
  });

  static const _hoursPerWeek = 24.0 * 7;

  @override
  void paint(Canvas canvas, Size size) {
    if (results.isEmpty) return;

    final leftPad = compact ? 6.0 : 46.0;
    final rightPad = compact ? 6.0 : 14.0;
    final topPad = compact ? 8.0 : 18.0;
    final bottomPad = compact ? 6.0 : 26.0;
    final plot = Rect.fromLTRB(leftPad, topPad, size.width - rightPad, size.height - bottomPad);
    if (plot.width <= 0 || plot.height <= 0) return;

    // ---- Time axis (hours since the first result) -----------------------
    final t0 = results.first.date;
    double hours(DateTime t) => t.difference(t0).inMinutes / 60;
    final lastResultH = hours(results.last.date);
    final nowH = math.max(hours(now), lastResultH);
    final historyH = math.max(nowH, 24.0);

    final showProjection = p.status == TrendStatus.improving && p.hasEta;
    var endH = nowH + historyH * .06;
    var etaInView = false;
    var etaH = 0.0;
    if (showProjection) {
      etaH = math.max(hours(p.eta!), nowH + 1);
      final horizon = etaH - nowH;
      // Don't let a far-off goal squash the real results into a corner.
      final cap = math.max(historyH * 2, 8 * _hoursPerWeek);
      etaInView = horizon <= cap;
      endH = nowH + (etaInView ? horizon * 1.06 : cap);
    }
    if (endH <= 0) endH = 24;

    // ---- Value axis ------------------------------------------------------
    var lo = math.min(goal, results.map((r) => r.value).reduce(math.min));
    var hi = math.max(goal, results.map((r) => r.value).reduce(math.max));
    lo = math.min(lo, p.level);
    hi = math.max(hi, p.level);
    var span = hi - lo;
    if (span <= 0) span = hi.abs() * .1 + 1;
    lo -= span * .16;
    hi += span * .16;

    double x(double h) => plot.left + (h / endH).clamp(0.0, 1.0) * plot.width;
    double y(double v) => plot.bottom - ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * plot.height;

    // ---- Grid and value labels ------------------------------------------
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: .06)
      ..strokeWidth = 1;
    const rows = 3;
    for (var i = 0; i <= rows; i++) {
      final v = lo + (hi - lo) * i / rows;
      final yy = y(v);
      canvas.drawLine(Offset(plot.left, yy), Offset(plot.right, yy), gridPaint);
      if (!compact) {
        _text(canvas, d.format(v, withUnit: false), Offset(plot.left - 8, yy),
            color: faint, size: 10, alignRight: true, centerY: true);
      }
    }

    // ---- Goal line -------------------------------------------------------
    final goalY = y(goal);
    _dashed(canvas, Offset(plot.left, goalY), Offset(plot.right, goalY),
        Paint()
          ..color = green.withValues(alpha: .85)
          ..strokeWidth = 1.5,
        dash: 6, gap: 5);
    if (!compact) {
      // Keep the label clear of the line the results are approaching from.
      final above = d.lowerIsBetter ? false : true;
      _text(canvas, 'Goal ${d.format(goal)}', Offset(plot.left + 4, goalY + (above ? -9 : 9)),
          color: green, size: 10, bold: true, centerY: true);
    }

    // ---- Today marker ----------------------------------------------------
    if (showProjection && !compact) {
      final tx = x(nowH);
      canvas.drawLine(
        Offset(tx, plot.top),
        Offset(tx, plot.bottom),
        Paint()
          ..color = Colors.white.withValues(alpha: .10)
          ..strokeWidth = 1,
      );
    }

    // ---- Results ---------------------------------------------------------
    final points = [for (final r in results) Offset(x(hours(r.date)), y(r.value))];

    if (points.length > 1) {
      final area = Path()..moveTo(points.first.dx, plot.bottom);
      for (final pt in points) {
        area.lineTo(pt.dx, pt.dy);
      }
      area
        ..lineTo(points.last.dx, plot.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, plot.top),
            Offset(0, plot.bottom),
            [purple.withValues(alpha: .28), purple.withValues(alpha: 0)],
          ),
      );

      final line = Path()..moveTo(points.first.dx, points.first.dy);
      for (final pt in points.skip(1)) {
        line.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = lightPurple
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // ---- Projection ------------------------------------------------------
    if (showProjection) {
      final startH = nowH;
      final stopH = etaInView ? etaH : endH;
      final path = Path();
      const steps = 28;
      for (var i = 0; i <= steps; i++) {
        final h = startH + (stopH - startH) * i / steps;
        final v = p.levelAfter((h - nowH) / _hoursPerWeek, d, goal);
        final pt = Offset(x(h), y(v));
        if (i == 0) {
          // Join the dashed line to the last real result.
          path.moveTo(points.last.dx, points.last.dy);
          path.lineTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      _dashedPath(
        canvas,
        path,
        Paint()
          ..color = lightPurple.withValues(alpha: .75)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );

      if (etaInView) {
        final target = Offset(x(etaH), goalY);
        canvas.drawCircle(target, 9, Paint()..color = green.withValues(alpha: .22));
        canvas.drawCircle(target, 5, Paint()..color = green);
      }
    } else if (p.status == TrendStatus.reached && p.eta != null) {
      final target = Offset(x(hours(p.eta!)), goalY);
      canvas.drawCircle(target, 10, Paint()..color = green.withValues(alpha: .22));
    }

    // ---- Result dots (on top of everything) -----------------------------
    for (var i = 0; i < points.length; i++) {
      final last = i == points.length - 1;
      final hit = d.reached(results[i].value, goal);
      canvas.drawCircle(points[i], last ? 6 : 4, Paint()..color = hit ? green : lightPurple);
      canvas.drawCircle(points[i], last ? 3 : 2, Paint()..color = Colors.white);
    }

    // ---- Date labels -----------------------------------------------------
    if (!compact) {
      final baseline = plot.bottom + 14;
      _text(canvas, shortDate(t0, now: now), Offset(plot.left, baseline),
          color: faint, size: 10, centerY: true);
      if (showProjection) {
        final todayX = x(nowH);
        // Skip "Today" when it would collide with either end label.
        if (todayX - plot.left > 70 && plot.right - todayX > 70) {
          _text(canvas, 'Today', Offset(todayX, baseline),
              color: muted, size: 10, centerX: true, centerY: true);
        }
        final endLabel = etaInView ? shortDate(p.eta!, now: now) : '${shortDate(p.eta!, now: now)} →';
        _text(canvas, endLabel, Offset(plot.right, baseline),
            color: green, size: 10, bold: true, alignRight: true, centerY: true);
      } else {
        _text(canvas, 'Today', Offset(plot.right, baseline),
            color: muted, size: 10, alignRight: true, centerY: true);
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at, {
    required Color color,
    double size = 11,
    bool bold = false,
    bool alignRight = false,
    bool centerX = false,
    bool centerY = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    if (alignRight) dx -= tp.width;
    if (centerX) dx -= tp.width / 2;
    final dy = centerY ? at.dy - tp.height / 2 : at.dy;
    tp.paint(canvas, Offset(dx, dy));
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 5, double gap = 4}) {
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    var done = 0.0;
    while (done < total) {
      final end = math.min(done + dash, total);
      canvas.drawLine(a + dir * done, a + dir * end, paint);
      done = end + gap;
    }
  }

  void _dashedPath(Canvas canvas, Path path, Paint paint, {double dash = 7, double gap = 6}) {
    for (final metric in path.computeMetrics()) {
      var done = 0.0;
      while (done < metric.length) {
        final end = math.min(done + dash, metric.length);
        canvas.drawPath(metric.extractPath(done, end), paint);
        done = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      old.results != results ||
      old.results.length != results.length ||
      old.goal != goal ||
      old.p != p ||
      old.compact != compact;
}

/// The three-item key under the chart.
class ChartLegend extends StatelessWidget {
  final bool showProjection;

  const ChartLegend({super.key, this.showProjection = true});

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label, {bool dashed = false}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 3,
              child: dashed
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 3; i++) Container(width: 4, height: 3, color: color),
                      ],
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: muted, fontSize: 11)),
          ],
        );

    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        item(lightPurple, 'Your results'),
        if (showProjection) item(lightPurple.withValues(alpha: .75), 'Projected', dashed: true),
        item(green, 'Goal', dashed: true),
      ],
    );
  }
}
