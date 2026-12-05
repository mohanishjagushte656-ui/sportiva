import 'package:flutter_test/flutter_test.dart';
import 'package:sportiva/logic/projection.dart';
import 'package:sportiva/models/athlete.dart';
import 'package:sportiva/models/sport.dart';

void main() {
  final d100 = disciplineById('ath_100');
  final jump = disciplineById('ath_lj');
  final now = DateTime(2026, 12, 5);

  ResultEntry r(int daysAgo, double v) =>
      ResultEntry(date: now.subtract(Duration(days: daysAgo)), value: v);

  Projection run(Discipline d, double goal, List<ResultEntry> results,
          {Experience exp = Experience.intermediate, int days = 4}) =>
      project(discipline: d, goal: goal, results: results, experience: exp, daysPerWeek: days, now: now);

  test('one result: estimate comes from the starting profile', () {
    final p = run(d100, 10.80, [r(0, 11.20)]);
    expect(p.status, TrendStatus.improving);
    expect(p.fromOwnTrend, isFalse);
    // ln(11.2/10.8) / 0.25% per week ≈ 14.5 weeks.
    expect(p.weeksFrom(now), closeTo(14.5, .3));
    expect(p.etaEarly!.isBefore(p.eta!), isTrue);
    expect(p.etaLate!.isAfter(p.eta!), isTrue);
  });

  test('beginners training more are projected to get there sooner', () {
    final slow = run(d100, 12.2, [r(0, 13.0)], exp: Experience.advanced, days: 2);
    final fast = run(d100, 12.2, [r(0, 13.0)], exp: Experience.beginner, days: 5);
    expect(fast.weeksFrom(now), lessThan(slow.weeksFrom(now)));
  });

  test('a steady trend drives the ETA once there is enough data', () {
    // 1% faster every week for 8 weeks, from 12.00.
    final results = [
      for (var w = 8; w >= 0; w--) r(w * 7, 12.0 * (1 - .01 * (8 - w))),
    ];
    final current = results.last.value; // 11.04
    final p = run(d100, 10.50, results);
    expect(p.status, TrendStatus.improving);
    expect(p.fromOwnTrend, isTrue);
    expect(p.weeklyRate, closeTo(.01, .0015));
    // ln(11.04/10.5) / 1% ≈ 5 weeks.
    expect(p.weeksFrom(now), closeTo(5.0, 1.0));
    expect(p.level, closeTo(current, .08));
  });

  test('higher-is-better events project upward', () {
    final results = [
      for (var w = 8; w >= 0; w--) r(w * 7, 4.80 + .03 * (8 - w)),
    ];
    final p = run(jump, 5.40, results);
    expect(p.status, TrendStatus.improving);
    expect(p.weeklyRate, greaterThan(0));
    expect(p.levelAfter(4, jump, 5.40), greaterThan(p.level));
    expect(p.levelAfter(500, jump, 5.40), 5.40);
  });

  test('a flat trend is reported as stalled, with no date', () {
    final results = [
      for (var w = 9; w >= 0; w--) r(w * 7, w.isEven ? 11.21 : 11.19),
    ];
    final p = run(d100, 10.80, results);
    expect(p.status, TrendStatus.stalled);
    expect(p.hasEta, isFalse);
  });

  test('getting slower is reported as declining', () {
    final results = [
      for (var w = 9; w >= 0; w--) r(w * 7, 11.0 + .03 * (9 - w)),
    ];
    final p = run(d100, 10.80, results);
    expect(p.status, TrendStatus.declining);
    expect(p.hasEta, isFalse);
  });

  test('goal already met', () {
    final p = run(d100, 10.80, [r(30, 11.0), r(10, 10.79), r(0, 10.9)]);
    expect(p.status, TrendStatus.reached);
    expect(p.eta, now.subtract(const Duration(days: 10)));
  });

  test('a goal years away is flagged rather than dated', () {
    final p = run(d100, 9.9, [r(0, 14.0)], exp: Experience.advanced, days: 2);
    expect(p.status, TrendStatus.distant);
    expect(p.hasEta, isFalse);
  });

  test('one bad day does not throw the estimate far', () {
    final steady = [for (var w = 8; w >= 1; w--) r(w * 7, 12.0 - .05 * (8 - w))];
    final withBadDay = [...steady, r(0, 12.3)];
    final p = run(d100, 11.0, withBadDay);
    // Level stays near the trend line (~11.6), not at the 12.3 outlier.
    expect(p.level, lessThan(12.0));
  });

  test('goal progress is a 0–1 fraction in either direction', () {
    expect(goalProgress(d100, 11.45, 11.20, 10.80), closeTo(.385, .01));
    expect(goalProgress(jump, 4.80, 5.00, 5.20), closeTo(.5, .01));
    expect(goalProgress(d100, 11.45, 11.60, 10.80), 0);
    expect(goalProgress(d100, 11.45, 10.70, 10.80), 1);
  });

  test('describeWeeks reads naturally', () {
    expect(describeWeeks(.4), 'under a week');
    expect(describeWeeks(6), 'about 6 weeks');
    expect(describeWeeks(20), 'about 5 months');
  });

  group('formatting', () {
    test('clock events round-trip', () {
      final d = disciplineById('ath_800');
      expect(d.format(125.3), '2:05.3');
      expect(d.parse('2:05.3'), closeTo(125.3, 1e-9));
      expect(d.format(59.96), '1:00.0');
      expect(disciplineById('ath_5000').format(1500), '25:00');
    });

    test('plain events accept units and commas', () {
      expect(d100.parse('11,25s'), 11.25);
      expect(d100.format(11.2), '11.20s');
      expect(disciplineById('cr_bowl').format(120), '120 km/h');
      expect(d100.validate(d100.parse('3')), isNotNull);
      expect(d100.validate(d100.parse('11.2')), isNull);
      expect(d100.goalSentence(10.8), 'Run 100m in 10.80s');
    });
  });
}
