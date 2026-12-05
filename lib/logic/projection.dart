import 'dart:math' as math;

import '../models/athlete.dart';
import '../models/sport.dart';

enum TrendStatus {
  /// A logged result already meets the goal.
  reached,

  /// Moving toward the goal; [Projection.eta] is set.
  improving,

  /// Enough results to see that progress has flattened.
  stalled,

  /// Enough results to see performance moving away from the goal.
  declining,

  /// Moving the right way, but more than three years out at this rate.
  distant,
}

class Projection {
  final TrendStatus status;

  /// Best estimate of the athlete's current level.
  final double level;

  /// Fractional improvement per week (0.004 = 0.4% better each week).
  final double weeklyRate;

  final DateTime? eta;
  final DateTime? etaEarly;
  final DateTime? etaLate;

  /// 0 = pure estimate from the starting profile, 1 = fully driven by the
  /// athlete's own logged results.
  final double evidence;
  final int resultCount;

  const Projection({
    required this.status,
    required this.level,
    required this.weeklyRate,
    required this.evidence,
    required this.resultCount,
    this.eta,
    this.etaEarly,
    this.etaLate,
  });

  bool get hasEta => eta != null;

  /// True once the athlete's own results outweigh the starting estimate.
  bool get fromOwnTrend => evidence >= .5;

  double weeksFrom(DateTime now) =>
      eta == null ? double.nan : eta!.difference(now).inHours / (24 * 7);

  /// Projected level [weeks] from now, never past the goal.
  double levelAfter(double weeks, Discipline d, double goal) {
    final sign = d.lowerIsBetter ? -1.0 : 1.0;
    final v = level * math.exp(sign * weeklyRate * weeks);
    if (d.lowerIsBetter) return math.max(v, goal);
    return math.min(v, goal);
  }
}

const double _maxWeeks = 156; // three years

/// Typical weekly improvement (as a fraction) before we have the athlete's
/// own data: the discipline's base rate, scaled by experience and how often
/// they train.
double baselineWeeklyRate(Discipline d, Experience exp, int daysPerWeek) {
  final levelFactor = switch (exp) {
    Experience.beginner => 1.8,
    Experience.intermediate => 1.0,
    Experience.advanced => .45,
  };
  final daysFactor = (daysPerWeek / 4).clamp(.5, 1.4);
  return d.baseRatePctPerWeek / 100 * levelFactor * daysFactor;
}

/// Estimates when the athlete will reach [goal].
///
/// With few results this leans on a typical rate for the discipline and the
/// athlete's level. As results accumulate it shifts to the athlete's own
/// trend: a recency-weighted fit of percentage change over time.
Projection project({
  required Discipline discipline,
  required double goal,
  required List<ResultEntry> results,
  required Experience experience,
  required int daysPerWeek,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final d = discipline;
  final sorted = [...results]..sort((a, b) => a.date.compareTo(b.date));
  final baseRate = baselineWeeklyRate(d, experience, daysPerWeek);

  if (sorted.isEmpty) {
    return Projection(
      status: TrendStatus.improving,
      level: d.defaultCurrent,
      weeklyRate: baseRate,
      evidence: 0,
      resultCount: 0,
    );
  }

  final latest = sorted.last.value;
  final best = sorted.map((r) => r.value).reduce(d.best);

  if (d.reached(best, goal)) {
    return Projection(
      status: TrendStatus.reached,
      level: best,
      weeklyRate: 0,
      evidence: 1,
      resultCount: sorted.length,
      eta: sorted.firstWhere((r) => d.reached(r.value, goal)).date,
    );
  }

  // --- The athlete's own trend -------------------------------------------
  final t0 = sorted.first.date;
  final spanDays = sorted.last.date.difference(t0).inHours / 24;
  final n = sorted.length;

  var evidence = 0.0;
  var observedRate = 0.0; // fraction per week, positive = getting better
  var observedSe = 0.0;
  var fittedLog = math.log(latest);

  if (n >= 3 && spanDays >= 10) {
    final xs = <double>[];
    final ys = <double>[];
    final ws = <double>[];
    for (final r in sorted) {
      final x = r.date.difference(t0).inHours / 24;
      xs.add(x);
      ys.add(math.log(r.value));
      // Recent results count more: weight halves every 45 days.
      ws.add(math.pow(.5, (spanDays - x) / 45).toDouble());
    }
    final sw = ws.reduce((a, b) => a + b);
    var mx = 0.0, my = 0.0;
    for (var i = 0; i < n; i++) {
      mx += ws[i] * xs[i];
      my += ws[i] * ys[i];
    }
    mx /= sw;
    my /= sw;
    var sxx = 0.0, sxy = 0.0;
    for (var i = 0; i < n; i++) {
      sxx += ws[i] * (xs[i] - mx) * (xs[i] - mx);
      sxy += ws[i] * (xs[i] - mx) * (ys[i] - my);
    }
    if (sxx > 0) {
      final slope = sxy / sxx; // log units per day
      final intercept = my - slope * mx;
      var sse = 0.0;
      for (var i = 0; i < n; i++) {
        final resid = ys[i] - (intercept + slope * xs[i]);
        sse += ws[i] * resid * resid;
      }
      final slopeSe = n > 2 ? math.sqrt((sse / (n - 2)) / sxx) : 0.0;

      final direction = d.lowerIsBetter ? -1.0 : 1.0;
      observedRate = direction * slope * 7;
      observedSe = slopeSe * 7;
      fittedLog = intercept + slope * spanDays;
      evidence = ((n - 2) / 5).clamp(0.0, 1.0) * (spanDays / 42).clamp(0.0, 1.0);
    }
  }

  // Level: trust the fitted line more as evidence grows, so one off day
  // doesn't swing the estimate.
  final level = math.exp(evidence * fittedLog + (1 - evidence) * math.log(latest));

  if (evidence >= .5 && observedRate <= baseRate * .1) {
    return Projection(
      status: observedRate < -baseRate * .1 ? TrendStatus.declining : TrendStatus.stalled,
      level: level,
      weeklyRate: observedRate,
      evidence: evidence,
      resultCount: n,
    );
  }

  final rate = evidence * observedRate + (1 - evidence) * baseRate;
  if (rate <= 0) {
    return Projection(
      status: TrendStatus.stalled,
      level: level,
      weeklyRate: rate,
      evidence: evidence,
      resultCount: n,
    );
  }

  final gap = (math.log(goal) - math.log(level)).abs();
  final weeks = gap / rate;
  if (weeks > _maxWeeks) {
    return Projection(
      status: TrendStatus.distant,
      level: level,
      weeklyRate: rate,
      evidence: evidence,
      resultCount: n,
    );
  }

  // Uncertainty: scatter in the athlete's own trend plus ±35% on the
  // typical rate, mixed in the same proportions as the estimate itself.
  final scatter = math.sqrt(
    math.pow(evidence * observedSe, 2) + math.pow((1 - evidence) * baseRate * .35, 2),
  );
  // Even a perfectly straight history doesn't promise a straight future —
  // gains slow as the goal gets closer — so the window never closes below
  // ±15% of the rate.
  final sd = math.max(scatter, rate * .15);
  final fastRate = rate + sd;
  final slowRate = math.max(rate - sd, rate * .4);

  DateTime at(double w) => today.add(Duration(hours: (w * 7 * 24).round()));

  return Projection(
    status: TrendStatus.improving,
    level: level,
    weeklyRate: rate,
    evidence: evidence,
    resultCount: n,
    eta: at(weeks),
    etaEarly: at(gap / fastRate),
    etaLate: at(math.min(gap / slowRate, _maxWeeks)),
  );
}

/// "about 3 weeks", "about 4 months".
String describeWeeks(double weeks) {
  if (weeks.isNaN) return '—';
  if (weeks < 1) return 'under a week';
  if (weeks < 1.5) return 'about a week';
  if (weeks < 10) return 'about ${weeks.round()} weeks';
  final months = weeks / 4.345;
  if (months < 18) return 'about ${months.round()} months';
  final years = months / 12;
  return 'about ${years.toStringAsFixed(1)} years';
}

/// Fraction of the way from [baseline] to [goal], 0–1.
double goalProgress(Discipline d, double baseline, double current, double goal) {
  final total = (goal - baseline).abs();
  if (total <= 0) return d.reached(current, goal) ? 1 : 0;
  final done = d.lowerIsBetter ? baseline - current : current - baseline;
  return (done / total).clamp(0.0, 1.0);
}
