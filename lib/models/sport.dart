import 'package:flutter/material.dart';

/// Whether a smaller or a larger number is the better performance.
enum MetricDirection { lowerIsBetter, higherIsBetter }

/// The kind of movement the camera analyses for a discipline.
enum Movement {
  sprint,
  distanceRun,
  shot,
  bowling,
  serve,

  /// No camera analysis (e.g. swimming — pose tracking is unreliable in water).
  none,
}

class Discipline {
  final String id;
  final String name;

  /// e.g. "100m time", "Bowling speed".
  final String metricLabel;
  final String unit;

  /// Goal sentence with `{v}` where the formatted value goes.
  final String goalTemplate;
  final MetricDirection direction;
  final int decimals;

  /// Show as m:ss instead of plain seconds.
  final bool clock;
  final double defaultCurrent;
  final double defaultGoal;
  final double min;
  final double max;
  final Movement movement;

  /// Typical improvement for an intermediate athlete training 4 days a week,
  /// in percent per week. Used until there are enough logged results to
  /// measure the athlete's own rate.
  final double baseRatePctPerWeek;

  const Discipline({
    required this.id,
    required this.name,
    required this.metricLabel,
    required this.unit,
    required this.goalTemplate,
    required this.direction,
    required this.decimals,
    required this.defaultCurrent,
    required this.defaultGoal,
    required this.min,
    required this.max,
    required this.movement,
    required this.baseRatePctPerWeek,
    this.clock = false,
  });

  bool get lowerIsBetter => direction == MetricDirection.lowerIsBetter;

  /// True when [a] is a better performance than [b].
  bool isBetter(double a, double b) => lowerIsBetter ? a < b : a > b;

  bool reached(double value, double goal) =>
      lowerIsBetter ? value <= goal : value >= goal;

  /// The better of two values.
  double best(double a, double b) => isBetter(a, b) ? a : b;

  String format(double v, {bool withUnit = true}) {
    if (clock) {
      // Round first so 59.96 doesn't render as "0:60.0".
      final factor = _pow10(decimals);
      final rounded = (v * factor).round() / factor;
      final minutes = rounded ~/ 60;
      final seconds = rounded - minutes * 60;
      final width = decimals > 0 ? decimals + 3 : 2;
      return '$minutes:${seconds.toStringAsFixed(decimals).padLeft(width, '0')}';
    }
    final number = v.toStringAsFixed(decimals);
    if (!withUnit) return number;
    return unit == 'km/h' ? '$number km/h' : '$number$unit';
  }

  /// Signed difference such as "-0.42s" or "+3%".
  String formatDelta(double delta) {
    final sign = delta > 0 ? '+' : (delta < 0 ? '−' : '');
    final number = delta.abs().toStringAsFixed(decimals);
    final suffix = clock ? 's' : (unit == 'km/h' ? ' km/h' : unit);
    return '$sign$number$suffix';
  }

  /// Accepts "11.2", "11,2", "11.2s", "2:05.3".
  double? parse(String input) {
    var text = input.trim().toLowerCase().replaceAll(',', '.');
    text = text.replaceAll(RegExp(r'[^0-9.:]'), '');
    if (text.isEmpty) return null;
    if (text.contains(':')) {
      final parts = text.split(':');
      if (parts.length != 2) return null;
      final minutes = int.tryParse(parts[0]);
      final seconds = double.tryParse(parts[1]);
      if (minutes == null || seconds == null || seconds >= 60) return null;
      return _round(minutes * 60 + seconds);
    }
    final value = double.tryParse(text);
    return value == null ? null : _round(value);
  }

  /// Stored values carry the same precision the app displays, so a typed
  /// "12.711" can't sit behind a "12.71" that doesn't quite reach the goal.
  double _round(double v) {
    final factor = _pow10(decimals);
    return (v * factor).round() / factor;
  }

  /// Null when [v] is plausible, otherwise a message for the user.
  String? validate(double? v) {
    if (v == null) {
      return clock ? 'Enter a time like 2:05.3' : 'Enter a number';
    }
    if (v < min || v > max) {
      return 'Should be between ${format(min)} and ${format(max)}';
    }
    return null;
  }

  String goalSentence(double goal) => goalTemplate.replaceAll('{v}', format(goal));

  String get inputHint => clock ? 'm:ss' : unit;

  static double _pow10(int n) {
    var r = 1.0;
    for (var i = 0; i < n; i++) {
      r *= 10;
    }
    return r;
  }
}

class Sport {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final List<Discipline> disciplines;

  const Sport({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.disciplines,
  });
}

const _lower = MetricDirection.lowerIsBetter;
const _higher = MetricDirection.higherIsBetter;

const List<Sport> sportsCatalog = [
  Sport(
    id: 'athletics',
    name: 'Athletics',
    icon: Icons.directions_run,
    color: Color(0xFF6C63FF),
    disciplines: [
      Discipline(
        id: 'ath_100',
        name: '100m Sprint',
        metricLabel: '100m time',
        unit: 's',
        goalTemplate: 'Run 100m in {v}',
        direction: _lower,
        decimals: 2,
        defaultCurrent: 12.80,
        defaultGoal: 12.20,
        min: 9.5,
        max: 40,
        movement: Movement.sprint,
        baseRatePctPerWeek: .25,
      ),
      Discipline(
        id: 'ath_200',
        name: '200m Sprint',
        metricLabel: '200m time',
        unit: 's',
        goalTemplate: 'Run 200m in {v}',
        direction: _lower,
        decimals: 2,
        defaultCurrent: 26.50,
        defaultGoal: 25.40,
        min: 19,
        max: 80,
        movement: Movement.sprint,
        baseRatePctPerWeek: .25,
      ),
      Discipline(
        id: 'ath_400',
        name: '400m',
        metricLabel: '400m time',
        unit: 's',
        goalTemplate: 'Run 400m in {v}',
        direction: _lower,
        decimals: 2,
        defaultCurrent: 60.00,
        defaultGoal: 57.00,
        min: 43,
        max: 180,
        movement: Movement.sprint,
        baseRatePctPerWeek: .30,
      ),
      Discipline(
        id: 'ath_800',
        name: '800m',
        metricLabel: '800m time',
        unit: 's',
        goalTemplate: 'Run 800m in {v}',
        direction: _lower,
        decimals: 1,
        clock: true,
        defaultCurrent: 150,
        defaultGoal: 142,
        min: 100,
        max: 480,
        movement: Movement.distanceRun,
        baseRatePctPerWeek: .40,
      ),
      Discipline(
        id: 'ath_1500',
        name: '1500m',
        metricLabel: '1500m time',
        unit: 's',
        goalTemplate: 'Run 1500m in {v}',
        direction: _lower,
        decimals: 1,
        clock: true,
        defaultCurrent: 330,
        defaultGoal: 312,
        min: 205,
        max: 900,
        movement: Movement.distanceRun,
        baseRatePctPerWeek: .45,
      ),
      Discipline(
        id: 'ath_5000',
        name: '5000m',
        metricLabel: '5K time',
        unit: 's',
        goalTemplate: 'Run 5K in {v}',
        direction: _lower,
        decimals: 0,
        clock: true,
        defaultCurrent: 1500,
        defaultGoal: 1410,
        min: 750,
        max: 3600,
        movement: Movement.distanceRun,
        baseRatePctPerWeek: .50,
      ),
      Discipline(
        id: 'ath_lj',
        name: 'Long Jump',
        metricLabel: 'Long jump distance',
        unit: 'm',
        goalTemplate: 'Jump {v}',
        direction: _higher,
        decimals: 2,
        defaultCurrent: 4.80,
        defaultGoal: 5.20,
        min: 1,
        max: 9,
        movement: Movement.sprint,
        baseRatePctPerWeek: .30,
      ),
    ],
  ),
  Sport(
    id: 'football',
    name: 'Football',
    icon: Icons.sports_soccer,
    color: Color(0xFF38B86C),
    disciplines: [
      Discipline(
        id: 'fb_30',
        name: '30m Sprint',
        metricLabel: '30m sprint time',
        unit: 's',
        goalTemplate: 'Sprint 30m in {v}',
        direction: _lower,
        decimals: 2,
        defaultCurrent: 4.60,
        defaultGoal: 4.35,
        min: 3.5,
        max: 10,
        movement: Movement.sprint,
        baseRatePctPerWeek: .20,
      ),
      Discipline(
        id: 'fb_yoyo',
        name: 'Yo-Yo Endurance Test',
        metricLabel: 'Yo-Yo test distance',
        unit: 'm',
        goalTemplate: 'Cover {v} in the Yo-Yo test',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 1200,
        defaultGoal: 1600,
        min: 40,
        max: 3600,
        movement: Movement.distanceRun,
        baseRatePctPerWeek: .90,
      ),
    ],
  ),
  Sport(
    id: 'cricket',
    name: 'Cricket',
    icon: Icons.sports_cricket,
    color: Color(0xFFFF9F43),
    disciplines: [
      Discipline(
        id: 'cr_bowl',
        name: 'Fast Bowling',
        metricLabel: 'Bowling speed',
        unit: 'km/h',
        goalTemplate: 'Bowl at {v}',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 110,
        defaultGoal: 120,
        min: 40,
        max: 165,
        movement: Movement.bowling,
        baseRatePctPerWeek: .35,
      ),
    ],
  ),
  Sport(
    id: 'basketball',
    name: 'Basketball',
    icon: Icons.sports_basketball,
    color: Color(0xFFFF6B4A),
    disciplines: [
      Discipline(
        id: 'bb_ft',
        name: 'Free Throws',
        metricLabel: 'Free-throw accuracy',
        unit: '%',
        goalTemplate: 'Make {v} of free throws',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 60,
        defaultGoal: 75,
        min: 1,
        max: 100,
        movement: Movement.shot,
        baseRatePctPerWeek: 1.2,
      ),
      Discipline(
        id: 'bb_3p',
        name: 'Three-Pointers',
        metricLabel: '3-point accuracy',
        unit: '%',
        goalTemplate: 'Make {v} of three-pointers',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 30,
        defaultGoal: 38,
        min: 1,
        max: 100,
        movement: Movement.shot,
        baseRatePctPerWeek: 1.4,
      ),
    ],
  ),
  Sport(
    id: 'tennis',
    name: 'Tennis',
    icon: Icons.sports_tennis,
    color: Color(0xFFE7D93F),
    disciplines: [
      Discipline(
        id: 'tn_speed',
        name: 'Serve Speed',
        metricLabel: 'First-serve speed',
        unit: 'km/h',
        goalTemplate: 'Serve at {v}',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 140,
        defaultGoal: 155,
        min: 40,
        max: 265,
        movement: Movement.serve,
        baseRatePctPerWeek: .35,
      ),
      Discipline(
        id: 'tn_in',
        name: 'First-Serve Accuracy',
        metricLabel: 'First serves in',
        unit: '%',
        goalTemplate: 'Land {v} of first serves',
        direction: _higher,
        decimals: 0,
        defaultCurrent: 50,
        defaultGoal: 62,
        min: 1,
        max: 100,
        movement: Movement.serve,
        baseRatePctPerWeek: 1.2,
      ),
    ],
  ),
  Sport(
    id: 'swimming',
    name: 'Swimming',
    icon: Icons.pool,
    color: Color(0xFF42A5F5),
    disciplines: [
      Discipline(
        id: 'sw_50',
        name: '50m Freestyle',
        metricLabel: '50m freestyle time',
        unit: 's',
        goalTemplate: 'Swim 50m free in {v}',
        direction: _lower,
        decimals: 2,
        defaultCurrent: 32.00,
        defaultGoal: 30.00,
        min: 20,
        max: 120,
        movement: Movement.none,
        baseRatePctPerWeek: .30,
      ),
      Discipline(
        id: 'sw_100',
        name: '100m Freestyle',
        metricLabel: '100m freestyle time',
        unit: 's',
        goalTemplate: 'Swim 100m free in {v}',
        direction: _lower,
        decimals: 1,
        clock: true,
        defaultCurrent: 72,
        defaultGoal: 68,
        min: 46,
        max: 240,
        movement: Movement.none,
        baseRatePctPerWeek: .30,
      ),
    ],
  ),
];

Sport sportById(String id) =>
    sportsCatalog.firstWhere((s) => s.id == id, orElse: () => sportsCatalog.first);

Discipline disciplineById(String id) {
  for (final sport in sportsCatalog) {
    for (final d in sport.disciplines) {
      if (d.id == id) return d;
    }
  }
  return sportsCatalog.first.disciplines.first;
}

Sport sportOfDiscipline(String disciplineId) {
  for (final sport in sportsCatalog) {
    if (sport.disciplines.any((d) => d.id == disciplineId)) return sport;
  }
  return sportsCatalog.first;
}
