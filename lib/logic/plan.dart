import 'package:flutter/material.dart';

import '../models/athlete.dart';
import '../models/sport.dart';

enum TaskKind {
  /// Part of the day's training session.
  training,

  /// Rest-day recovery habit.
  recovery,

  /// Drill prescribed by the latest form analysis.
  formFocus,

  /// Prompt to film a new form check.
  formCheck,

  /// Prompt to measure and log a result.
  test,
}

class PlanTask {
  /// Stable for a given day, so ticks survive the plan being regenerated.
  final String id;
  final String title;
  final String detail;
  final TaskKind kind;

  const PlanTask({
    required this.id,
    required this.title,
    required this.kind,
    this.detail = '',
  });

  /// Core tasks define whether the day counts toward the streak; the extras
  /// (form focus, tests) depend on what the athlete has logged.
  bool get isCore => kind == TaskKind.training || kind == TaskKind.recovery;
}

class DayPlan {
  final DateTime date;
  final String title;
  final IconData icon;
  final bool isRest;
  final List<PlanTask> tasks;

  const DayPlan({
    required this.date,
    required this.title,
    required this.icon,
    required this.isRest,
    required this.tasks,
  });

  Iterable<PlanTask> get coreTasks => tasks.where((t) => t.isCore);
}

class TrainingPhase {
  final int number;
  final String name;
  final int weekInPhase;

  /// 1-based week since the athlete started.
  final int week;

  const TrainingPhase(this.number, this.name, this.weekInPhase, this.week);

  String get weeksLabel {
    final first = (number - 1) * 4 + 1;
    return 'Weeks $first–${first + 3}';
  }
}

TrainingPhase phaseFor(DateTime date, DateTime startedAt) {
  final days = dateOnly(date).difference(weekStart(startedAt)).inDays;
  final weekIndex = days < 0 ? 0 : days ~/ 7;
  final number = weekIndex ~/ 4 + 1;
  final name = switch (number) {
    1 => 'Foundation',
    _ => number.isEven ? 'Build' : 'Sharpen',
  };
  return TrainingPhase(number, name, weekIndex % 4 + 1, weekIndex + 1);
}

// ---------------------------------------------------------------------------
// Session library
// ---------------------------------------------------------------------------

class _Ctx {
  final int level; // 0 beginner, 1 intermediate, 2 advanced
  final bool build; // Build phase adds one rep/set of volume
  const _Ctx(this.level, this.build);

  /// Picks a count for the athlete's level; +1 in a Build phase.
  int n(int beginner, int intermediate, int advanced) {
    final base = [beginner, intermediate, advanced][level];
    return build ? base + 1 : base;
  }

  /// Picks a duration for the athlete's level; +10% in a Build phase.
  int mins(int beginner, int intermediate, int advanced) {
    final base = [beginner, intermediate, advanced][level];
    return build ? (base * 1.1).round() : base;
  }
}

class _Session {
  final String title;
  final IconData icon;
  final List<String> Function(_Ctx c) tasks;
  final bool isRecovery;
  const _Session(this.title, this.icon, this.tasks, {this.isRecovery = false});
}

final _recovery = _Session(
  'Recovery',
  Icons.self_improvement,
  (c) => [
    'Easy aerobic work · ${c.mins(15, 20, 25)} min',
    'Mobility flow · 10 min',
    'Stretch hips, hamstrings and calves',
  ],
  isRecovery: true,
);

/// Six sessions per movement, in the order
/// [key 1, strength, recovery, key 2, key 3, extra].
final Map<Movement, List<_Session>> _library = {
  Movement.sprint: [
    _Session('Acceleration', Icons.speed, (c) => [
          'Dynamic warm-up · 10 min',
          '${c.n(3, 4, 5)} × 20m acceleration from a 3-point start',
          '${c.n(2, 3, 4)} × 40m sprint · full recovery',
          '${c.n(2, 3, 3)} × 5 bounds',
          'Core circuit · 8 min',
        ]),
    _Session('Strength', Icons.fitness_center, (c) => [
          'Squats ${c.n(3, 4, 5)} × 5',
          'Romanian deadlift 3 × 6',
          'Split squats 3 × 8 each leg',
          'Calf raises 3 × 12',
          'Core circuit · 8 min',
        ]),
    _recovery,
    _Session('Maximum velocity', Icons.flash_on, (c) => [
          'Sprint drills: A-skips, B-skips, straight-leg bounds',
          '${c.n(3, 4, 5)} × flying 20m',
          '${c.n(2, 3, 3)} × 60m at 95%',
          'Plyometrics: ${c.n(2, 3, 4)} × 6 hurdle hops',
        ]),
    _Session('Speed endurance', Icons.directions_run, (c) => [
          'Warm-up · 12 min',
          '${c.n(2, 3, 4)} × 120m at 90%',
          '2 × 80m',
          'Running mechanics: wall drives 3 × 10',
          'Cool-down jog · 8 min',
        ]),
    _Session('Technique', Icons.track_changes, (c) => [
          'Wicket runs ${c.n(3, 4, 5)} × 30m',
          'Block starts × ${c.n(4, 5, 6)}',
          'A-march → A-skip → A-run, 3 × 20m each',
          'Mobility flow · 10 min',
        ]),
  ],
  Movement.distanceRun: [
    _Session('Intervals', Icons.speed, (c) => [
          'Warm-up jog · 12 min',
          '${c.n(4, 6, 8)} × 400m at goal pace · 90s rest',
          'Strides 4 × 80m',
          'Cool-down jog · 10 min',
        ]),
    _Session('Strength', Icons.fitness_center, (c) => [
          'Squats 3 × 8',
          'Single-leg deadlift 3 × 8 each leg',
          'Calf raises 3 × 15',
          'Plank ${c.n(2, 3, 4)} × 45s',
        ]),
    _Session('Easy run', Icons.self_improvement, (c) => [
          'Easy run · ${c.mins(20, 30, 40)} min at conversational pace',
          'Mobility flow · 10 min',
          'Stretch calves and hips',
        ], isRecovery: true),
    _Session('Tempo', Icons.timer_outlined, (c) => [
          'Warm-up jog · 10 min',
          'Tempo run · ${c.mins(12, 20, 25)} min, comfortably hard',
          'Cool-down jog · 8 min',
        ]),
    _Session('Long run', Icons.landscape_outlined, (c) => [
          'Long easy run · ${c.mins(35, 55, 75)} min',
          'Refuel within 30 minutes',
          'Stretch calves, quads and hips',
        ]),
    _Session('Hills & strides', Icons.terrain, (c) => [
          'Warm-up jog · 12 min',
          '${c.n(4, 6, 8)} × 30s hill sprints · walk back',
          'Strides ${c.n(4, 6, 6)} × 80m',
          'Cool-down jog · 8 min',
        ]),
  ],
  Movement.shot: [
    _Session('Form shooting', Icons.sports_basketball, (c) => [
          'One-hand form shots × ${c.n(30, 40, 50)} from 1–2 m',
          'Elbow-in wall drill 3 × 15',
          'Free throws × ${c.n(30, 50, 60)} — count your makes',
          'Core circuit · 8 min',
        ]),
    _Session('Legs & core', Icons.fitness_center, (c) => [
          'Squats 3 × 8',
          'Calf raises 3 × 15',
          'Jump-stop into shot × ${c.n(15, 20, 25)}',
          'Plank ${c.n(2, 3, 4)} × 45s',
        ]),
    _recovery,
    _Session('Shooting volume', Icons.repeat, (c) => [
          'Spot shooting: 5 spots × ${c.n(8, 10, 12)}',
          'Catch-and-shoot × ${c.n(20, 30, 40)}',
          'Free throws × ${c.n(20, 30, 40)} while tired',
        ]),
    _Session('Pressure shooting', Icons.local_fire_department, (c) => [
          'Make ${c.n(5, 7, 10)} free throws in a row to finish',
          '1-and-1 sets × ${c.n(8, 10, 12)}',
          'Game-speed pull-ups × ${c.n(15, 20, 25)}',
        ]),
    _Session('Shot mechanics', Icons.track_changes, (c) => [
          'Seated form shots × ${c.n(20, 30, 30)}',
          'Guide-hand-off shots × ${c.n(20, 30, 30)}',
          'Arc shots over a raised target × 20',
          'Mobility flow · 10 min',
        ]),
  ],
  Movement.bowling: [
    _Session('Rhythm & run-up', Icons.sports_cricket, (c) => [
          'Run-up rhythm drills × ${c.n(6, 8, 10)}',
          'Standing-start bowls × ${c.n(12, 18, 24)}',
          'Front-arm pull drill 3 × 10',
          'Core circuit · 8 min',
        ]),
    _Session('Strength & power', Icons.fitness_center, (c) => [
          'Med-ball slams 3 × 8',
          'Split squats 3 × 8 each leg',
          'Rotational med-ball throws 3 × 8 each side',
          'Shoulder band work · 8 min',
        ]),
    _recovery,
    _Session('Bowling spell', Icons.flash_on, (c) => [
          '2 warm-up overs at 70%',
          '${c.n(3, 4, 5)} overs at full pace',
          'Target bowling × 12 — hit a marker on a good length',
          'Cool-down and shoulder mobility',
        ]),
    _Session('Speed', Icons.speed, (c) => [
          'Dynamic warm-up · 10 min',
          '${c.n(4, 5, 6)} × 20m sprints',
          'Bounds 3 × 5',
          'Core circuit · 8 min',
        ]),
    _Session('Action drills', Icons.track_changes, (c) => [
          'One-step bowls over a braced front leg × 18',
          'Bowl over a raised rope for a high arm × 18',
          'Follow-through holds × 10',
          'Mobility flow · 10 min',
        ]),
  ],
  Movement.serve: [
    _Session('Serve technique', Icons.sports_tennis, (c) => [
          'Toss consistency × ${c.n(20, 30, 40)}',
          'Trophy-position pause serves × ${c.n(15, 20, 25)}',
          'Serves to targets × ${c.n(30, 40, 50)}',
          'Shoulder band work · 8 min',
        ]),
    _Session('Power', Icons.fitness_center, (c) => [
          'Med-ball overhead throws 3 × 8',
          'Squat jumps 3 × 6',
          'Rotational med-ball throws 3 × 8 each side',
          'Core circuit · 8 min',
        ]),
    _recovery,
    _Session('Serve volume', Icons.repeat, (c) => [
          'First serves × ${c.n(40, 50, 60)} — count how many land in',
          'Second serves × ${c.n(20, 30, 40)}',
          'Serve + first shot patterns × ${c.n(10, 15, 20)}',
        ]),
    _Session('Footwork & speed', Icons.speed, (c) => [
          'Split-step and first-step drills · 10 min',
          '${c.n(4, 5, 6)} × 10m sprints',
          'Lateral shuffles 3 × 20s',
          'Core circuit · 8 min',
        ]),
    _Session('Serve under pressure', Icons.local_fire_department, (c) => [
          'Serve games to 7 against a target',
          'Second serves at 30–40 down × ${c.n(10, 15, 20)}',
          'Mobility flow · 10 min',
        ]),
  ],
  Movement.none: [
    _Session('Technique', Icons.pool, (c) => [
          'Warm-up · 300m easy',
          'Catch-up and fingertip-drag drills ${c.n(4, 6, 8)} × 50m',
          'Streamline push-offs × 8',
          'Cool-down · 200m',
        ]),
    _Session('Dryland', Icons.fitness_center, (c) => [
          'Pull-ups or band pulls 3 × 8',
          'Squat jumps 3 × 6',
          'Plank ${c.n(2, 3, 4)} × 45s',
          'Shoulder mobility · 8 min',
        ]),
    _recovery,
    _Session('Sprint set', Icons.flash_on, (c) => [
          'Warm-up · 400m',
          '${c.n(6, 8, 10)} × 25m max effort · 60s rest',
          '4 × 50m at race pace',
          'Cool-down · 200m',
        ]),
    _Session('Aerobic set', Icons.waves, (c) => [
          '${c.n(6, 8, 12)} × 100m steady · 20s rest',
          'Kick set 4 × 50m',
          'Cool-down · 200m',
        ]),
    _Session('Starts & turns', Icons.track_changes, (c) => [
          'Dive starts × ${c.n(6, 8, 10)}',
          'Turns at race speed × ${c.n(8, 10, 12)}',
          'Breakouts 6 × 15m',
        ]),
  ],
};

final _longJump = _Session('Jump technique', Icons.track_changes, (c) => [
      'Approach run-throughs × 6',
      'Short-approach jumps × ${c.n(6, 8, 10)}',
      'Penultimate-step drill 3 × 6',
      'Landing drills × 6',
    ]);

/// Which library slot (or null = rest) falls on Mon..Sun for a given
/// number of training days.
const Map<int, List<int?>> _weekLayout = {
  2: [null, 0, null, null, 3, null, null],
  3: [0, null, 3, null, 4, null, null],
  4: [0, 1, null, 3, null, 4, null],
  5: [0, 1, 2, 3, 4, null, null],
  6: [0, 1, 2, 3, 4, 5, null],
};

_Session? _sessionFor(DateTime date, AthleteProfile p) {
  final days = p.daysPerWeek.clamp(2, 6);
  final slot = _weekLayout[days]![date.weekday - 1];
  if (slot == null) return null;
  final d = p.discipline;
  // Long jumpers swap the generic technique day for jump work, and get it
  // even on a shorter week in place of speed endurance.
  if (d.id == 'ath_lj' && (slot == 5 || (slot == 4 && days < 6))) return _longJump;
  return _library[d.movement]![slot];
}

/// Builds the goals for [date].
///
/// [latestReport] and [results] only affect the extra tasks (form focus,
/// form check, test day); the core session is a pure function of the date
/// and profile.
DayPlan planFor(
  DateTime date,
  AthleteProfile profile, {
  FormReport? latestReport,
  List<ResultEntry> results = const [],
}) {
  final day = dateOnly(date);
  final key = dayKey(day);
  final d = profile.discipline;
  final phase = phaseFor(day, profile.startedAt);
  final ctx = _Ctx(profile.experience.index, phase.name == 'Build');
  final session = _sessionFor(day, profile);

  if (session == null) {
    return DayPlan(
      date: day,
      title: 'Rest & recover',
      icon: Icons.bedtime_outlined,
      isRest: true,
      tasks: [
        PlanTask(id: '$key|r0', title: 'Mobility flow · 10 min', kind: TaskKind.recovery),
        PlanTask(id: '$key|r1', title: 'Walk or easy movement · 20 min', kind: TaskKind.recovery),
        PlanTask(id: '$key|r2', title: 'Sleep 8+ hours tonight', kind: TaskKind.recovery),
      ],
    );
  }

  final items = session.tasks(ctx);
  final tasks = <PlanTask>[
    for (var i = 0; i < items.length; i++)
      PlanTask(id: '$key|t$i', title: items[i], kind: TaskKind.training),
  ];

  if (!session.isRecovery) {
    final focus = latestReport?.priority;
    if (focus != null) {
      tasks.add(PlanTask(
        id: '$key|focus',
        title: focus.drill,
        detail: 'Form focus · ${focus.title}: ${focus.cue}',
        kind: TaskKind.formFocus,
      ));
    }

    final lastResult = results.isEmpty
        ? null
        : results.map((r) => r.date).reduce((a, b) => a.isAfter(b) ? a : b);
    final resultToday = lastResult != null && dateOnly(lastResult) == day;
    if (lastResult == null || resultToday || day.difference(dateOnly(lastResult)).inDays >= 14) {
      tasks.add(PlanTask(
        id: '$key|test',
        title: 'Test day: measure and log your ${d.metricLabel.toLowerCase()}',
        detail: 'A result every two weeks keeps your estimate honest.',
        kind: TaskKind.test,
      ));
    }

    if (d.movement != Movement.none) {
      final last = latestReport?.date;
      final checkedToday = last != null && dateOnly(last) == day;
      if (last == null || checkedToday || day.difference(dateOnly(last)).inDays >= 7) {
        tasks.add(PlanTask(
          id: '$key|formcheck',
          title: 'Film a form check',
          detail: 'Ten seconds on camera shows what to fix next.',
          kind: TaskKind.formCheck,
        ));
      }
    }
  }

  return DayPlan(
    date: day,
    title: session.title,
    icon: session.icon,
    isRest: false,
    tasks: tasks,
  );
}

/// Mon–Sun plans for the week containing [anyDay].
List<DayPlan> weekPlan(
  DateTime anyDay,
  AthleteProfile profile, {
  FormReport? latestReport,
  List<ResultEntry> results = const [],
}) {
  final monday = weekStart(anyDay);
  final today = dateOnly(DateTime.now());
  return [
    for (var i = 0; i < 7; i++)
      () {
        final day = monday.add(Duration(days: i));
        // Extras are only meaningful for today; other days show the core
        // session so the week view doesn't shift as results come in.
        return day == today
            ? planFor(day, profile, latestReport: latestReport, results: results)
            : _corePlan(day, profile);
      }(),
  ];
}

DayPlan _corePlan(DateTime day, AthleteProfile profile) {
  final full = planFor(
    day,
    profile,
    // A result "today" relative to that day suppresses nothing; pass a
    // recent one so no test task is added.
    results: [ResultEntry(date: day.subtract(const Duration(days: 1)), value: 0)],
  );
  return DayPlan(
    date: full.date,
    title: full.title,
    icon: full.icon,
    isRest: full.isRest,
    tasks: full.coreTasks.toList(),
  );
}

/// The core (streak-defining) task ids for [day].
List<String> coreTaskIds(DateTime day, AthleteProfile profile) =>
    _corePlan(dateOnly(day), profile).tasks.map((t) => t.id).toList();

bool isTrainingDay(DateTime day, AthleteProfile profile) =>
    _sessionFor(dateOnly(day), profile) != null;
