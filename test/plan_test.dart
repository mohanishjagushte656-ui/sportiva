import 'package:flutter_test/flutter_test.dart';
import 'package:sportiva/logic/plan.dart';
import 'package:sportiva/models/athlete.dart';

void main() {
  // Monday 30 Nov 2026.
  final monday = DateTime(2026, 11, 30);

  AthleteProfile profile({
    String discipline = 'ath_100',
    int days = 5,
    Experience exp = Experience.intermediate,
  }) =>
      AthleteProfile(
        name: 'Test',
        disciplineId: discipline,
        baseline: 12.8,
        goal: 12.2,
        experience: exp,
        daysPerWeek: days,
        startedAt: monday,
      );

  // A recent result so no "test day" task is added unless a test wants one.
  final recent = [ResultEntry(date: monday.subtract(const Duration(days: 1)), value: 12.8)];

  test('a 5-day sprint week follows the original plan', () {
    final week = [
      for (var i = 0; i < 7; i++)
        planFor(monday.add(Duration(days: i)), profile(), results: recent),
    ];
    expect(week.map((d) => d.title).toList(), [
      'Acceleration',
      'Strength',
      'Recovery',
      'Maximum velocity',
      'Speed endurance',
      'Rest & recover',
      'Rest & recover',
    ]);
    expect(week[0].isRest, isFalse);
    expect(week[5].isRest, isTrue);
    expect(week[5].tasks, hasLength(3));
  });

  test('training days match the days chosen', () {
    for (var days = 2; days <= 6; days++) {
      final p = profile(days: days);
      final count = [
        for (var i = 0; i < 7; i++) isTrainingDay(monday.add(Duration(days: i)), p),
      ].where((t) => t).length;
      expect(count, days);
    }
  });

  test('volume scales with experience', () {
    final beginner = planFor(monday, profile(exp: Experience.beginner), results: recent);
    final advanced = planFor(monday, profile(exp: Experience.advanced), results: recent);
    expect(beginner.tasks[1].title, startsWith('3 × 20m'));
    expect(advanced.tasks[1].title, startsWith('5 × 20m'));
  });

  test('phases advance every four weeks and Build adds volume', () {
    final p = profile();
    expect(phaseFor(monday, p.startedAt).name, 'Foundation');
    final week5 = monday.add(const Duration(days: 28));
    final phase = phaseFor(week5, p.startedAt);
    expect(phase.number, 2);
    expect(phase.name, 'Build');
    expect(phase.weeksLabel, 'Weeks 5–8');
    expect(planFor(week5, p, results: [ResultEntry(date: week5, value: 12.5)]).tasks[1].title,
        startsWith('5 × 20m'));
  });

  test('task ids are stable and unique per day', () {
    final a = planFor(monday, profile(), results: recent);
    final b = planFor(monday, profile(), results: recent);
    expect(a.tasks.map((t) => t.id), b.tasks.map((t) => t.id));
    expect(a.tasks.map((t) => t.id).toSet(), hasLength(a.tasks.length));
    expect(a.tasks.first.id, '2026-11-30|t0');
    expect(coreTaskIds(monday, profile()), a.coreTasks.map((t) => t.id));
  });

  test('the weakest form check becomes a daily drill', () {
    final report = FormReport(
      date: monday.subtract(const Duration(days: 2)),
      disciplineId: 'ath_100',
      score: 62,
      confidence: 1,
      seconds: 3,
      frames: 90,
      checks: const [
        FormCheck(id: 'a', title: 'Knee drive', value: 40, unit: '°', lo: 65, hi: 95, score: 20,
            finding: '', cue: 'Punch the knee up.', drill: 'A-skips 3 × 20m'),
        FormCheck(id: 'b', title: 'Posture', value: 8, unit: '°', lo: 2, hi: 14, score: 100,
            finding: '', cue: 'Stay tall.', drill: 'Wicket runs'),
      ],
    );
    final plan = planFor(monday, profile(), latestReport: report, results: recent);
    final focus = plan.tasks.singleWhere((t) => t.kind == TaskKind.formFocus);
    expect(focus.title, 'A-skips 3 × 20m');
    expect(focus.detail, contains('Knee drive'));
    // Checked two days ago, so no new form-check prompt yet.
    expect(plan.tasks.any((t) => t.kind == TaskKind.formCheck), isFalse);
    // Not added on a recovery day.
    final wednesday = planFor(monday.add(const Duration(days: 2)), profile(),
        latestReport: report, results: recent);
    expect(wednesday.tasks.any((t) => t.kind == TaskKind.formFocus), isFalse);
  });

  test('prompts for a form check and a test when they are due', () {
    final stale = [ResultEntry(date: monday.subtract(const Duration(days: 20)), value: 12.8)];
    final plan = planFor(monday, profile(), results: stale);
    expect(plan.tasks.any((t) => t.kind == TaskKind.formCheck), isTrue);
    expect(plan.tasks.any((t) => t.kind == TaskKind.test), isTrue);

    // Swimming has no camera analysis, so no form-check prompt.
    final swim = planFor(monday, profile(discipline: 'sw_50'), results: stale);
    expect(swim.tasks.any((t) => t.kind == TaskKind.formCheck), isFalse);
  });

  test('long jumpers get jump technique work', () {
    final friday = monday.add(const Duration(days: 4));
    expect(planFor(friday, profile(discipline: 'ath_lj'), results: recent).title, 'Jump technique');
  });

  test('every movement has a full week of sessions', () {
    for (final id in ['ath_100', 'ath_5000', 'bb_ft', 'cr_bowl', 'tn_speed', 'sw_50']) {
      final p = profile(discipline: id, days: 6);
      for (var i = 0; i < 7; i++) {
        final plan = planFor(monday.add(Duration(days: i)), p, results: recent);
        expect(plan.tasks, isNotEmpty, reason: '$id day $i');
        expect(plan.title, isNotEmpty);
      }
    }
  });
}
