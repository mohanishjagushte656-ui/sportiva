import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/coach.dart';
import '../logic/plan.dart';
import '../logic/projection.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../nav.dart';
import '../theme.dart';
import '../widgets/progress_chart.dart';
import '../widgets/stat_tile.dart';
import '../widgets/store_builder.dart';
import 'capture_screen.dart';
import 'progress_tab.dart';

/// "0.60s", "15%", "10 km/h" — a distance from the goal, without a sign.
String gapText(Discipline d, double gap) {
  final number = gap.abs().toStringAsFixed(d.decimals);
  final suffix = d.clock ? 's' : (d.unit == 'km/h' ? ' km/h' : d.unit);
  return '$number$suffix';
}

String _greeting(DateTime now) {
  if (now.hour < 5) return 'Good evening';
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 17) return 'Good afternoon';
  return 'Good evening';
}

class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreBuilder(builder: (context) {
      final now = DateTime.now();
      final profile = store.profile!;
      final d = profile.discipline;
      final p = store.projection;
      final plan = store.today;
      final name = profile.name.isEmpty ? 'Athlete' : profile.name;

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 35),
        children: [
          Text('${_greeting(now)}, $name 👋', style: TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 7),
          const Text('Your performance', style: TextStyle(fontSize: 29, fontWeight: FontWeight.bold)),
          const SizedBox(height: 22),
          _PerformanceHero(discipline: d, projection: p),
          const SizedBox(height: 18),
          _GoalCard(profile: profile, projection: p, now: now),
          const SizedBox(height: 24),
          SectionLabel(
            "Today's goals",
            trailing: Text(
              '${weekdayName(now)} ${shortDate(now, now: now)}',
              style: TextStyle(color: faint, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          _TodayCard(plan: plan, phase: phaseFor(now, profile.startedAt)),
          const SizedBox(height: 24),
          const SectionLabel('This week'),
          const SizedBox(height: 12),
          _WeekCard(now: now),
          const SizedBox(height: 24),
          SectionLabel(
            'Performance trend',
            trailing: Text(
              d.lowerIsBetter ? 'Lower is better' : 'Higher is better',
              style: TextStyle(color: faint, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
            onTap: () => homeTab.value = 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProgressChart(
                  results: store.results,
                  discipline: d,
                  goal: profile.goal,
                  projection: p,
                  height: 170,
                  now: now,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ChartLegend(showProjection: p.status == TrendStatus.improving),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionLabel("Coach's note"),
          const SizedBox(height: 12),
          _CoachNote(now: now),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: StatTile(Icons.local_fire_department, '${store.streak}', 'Day streak'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(Icons.check_circle_outline, '${store.totalSessionsDone}', 'Sessions done'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  d.lowerIsBetter ? Icons.trending_down : Icons.trending_up,
                  d.formatDelta(store.bestValue - profile.baseline),
                  'Since start',
                ),
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _PerformanceHero extends StatelessWidget {
  final Discipline discipline;
  final Projection projection;

  const _PerformanceHero({required this.discipline, required this.projection});

  @override
  Widget build(BuildContext context) {
    final d = discipline;
    final latest = store.latestValue;
    final best = store.bestValue;
    final baseline = store.profile!.baseline;

    final (IconData icon, String label) = switch (projection.status) {
      TrendStatus.reached => (Icons.emoji_events, 'Goal hit'),
      TrendStatus.stalled => (Icons.trending_flat, 'Flat'),
      TrendStatus.declining => (d.lowerIsBetter ? Icons.trending_up : Icons.trending_down, 'Slipping'),
      _ => d.isBetter(best, baseline)
          ? (d.lowerIsBetter ? Icons.trending_down : Icons.trending_up, 'Improving')
          : (Icons.rocket_launch_outlined, 'Building'),
    };

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [purple, deepPurple]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.name.toUpperCase(),
                  style: const TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 9),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    d.format(latest),
                    style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900, height: 1.05),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  best == latest
                      ? 'Current personal benchmark'
                      : 'Latest result · best ${d.format(best)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Icon(icon, color: Colors.white),
                const SizedBox(height: 3),
                Text(label, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final AthleteProfile profile;
  final Projection projection;
  final DateTime now;

  const _GoalCard({required this.profile, required this.projection, required this.now});

  @override
  Widget build(BuildContext context) {
    final d = profile.discipline;
    final p = projection;
    final best = store.bestValue;
    final reached = p.status == TrendStatus.reached;
    final progress = reached ? 1.0 : goalProgress(d, profile.baseline, best, profile.goal);

    final (IconData icon, Color color, String title, String detail) = switch (p.status) {
      TrendStatus.reached => (
          Icons.emoji_events,
          green,
          'Reached on ${shortDate(p.eta!, now: now)}',
          'Set your next target in Settings',
        ),
      TrendStatus.improving => (
          Icons.event_available,
          green,
          'Estimated ${shortDate(p.eta!, now: now)}',
          '${describeWeeks(p.weeksFrom(now))} to go',
        ),
      TrendStatus.stalled => (
          Icons.trending_flat,
          amber,
          'No estimate right now',
          'Progress has flattened — see your coach',
        ),
      TrendStatus.declining => (
          Icons.trending_down,
          coral,
          'No estimate right now',
          'Recent results are slipping',
        ),
      TrendStatus.distant => (
          Icons.hourglass_bottom,
          amber,
          'More than 3 years away',
          'At your current rate of progress',
        ),
    };

    return AppCard(
      onTap: () => homeTab.value = 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            'Your goal',
            trailing: Text(
              '${(progress * 100).round()}%',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            d.goalSentence(profile.goal),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: hairline,
              valueColor: AlwaysStoppedAnimation<Color>(reached ? green : purple),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            reached ? 'Goal reached' : '${gapText(d, best - profile.goal)} from goal',
            style: TextStyle(color: faint, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: hairline),
          const SizedBox(height: 14),
          Row(
            children: [
              IconBadge(icon, color: color, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(detail, style: TextStyle(color: muted, fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: faint),
            ],
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final DayPlan plan;
  final TrainingPhase phase;

  const _TodayCard({required this.plan, required this.phase});

  void _onTap(BuildContext context, PlanTask task) {
    switch (task.kind) {
      case TaskKind.test:
        if (!store.isDone(task)) showLogResultSheet(context);
      case TaskKind.formCheck:
        if (!store.isDone(task)) openFormCheck(context);
      case TaskKind.training || TaskKind.recovery || TaskKind.formFocus:
        store.toggleTask(task);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = plan.tasks.length;
    final done = plan.tasks.where(store.isDone).length;
    final complete = total > 0 && done == total;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      borderColor: complete ? green.withValues(alpha: .5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(plan.icon, color: complete ? green : lightPurple),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(
                      'Phase ${phase.number} · ${phase.name} · week ${phase.week}',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '$done/$total',
                style: TextStyle(
                  color: complete ? green : lightPurple,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 6,
              backgroundColor: hairline,
              valueColor: AlwaysStoppedAnimation<Color>(complete ? green : purple),
            ),
          ),
          const SizedBox(height: 6),
          for (final task in plan.tasks)
            _TaskRow(task: task, done: store.isDone(task), onTap: () => _onTap(context, task)),
          if (complete)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.celebration, color: green, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      plan.isRest ? 'Recovery done. See you tomorrow.' : 'Day complete. That\'s how goals get hit.',
                      style: const TextStyle(color: green, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  final PlanTask task;
  final bool done;
  final VoidCallback onTap;

  const _TaskRow({required this.task, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final opensSomething = task.kind == TaskKind.test || task.kind == TaskKind.formCheck;
    final String? tag = switch (task.kind) {
      TaskKind.formFocus => 'Form focus',
      TaskKind.formCheck => 'Camera',
      TaskKind.test => 'Test',
      _ => null,
    };
    // The form-focus detail starts with its own "Form focus ·" label.
    final detail = task.detail.replaceFirst('Form focus · ', '');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: done ? green : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: done ? green : faint, width: 2),
              ),
              child: done ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tag != null) ...[
                    Pill(tag, color: task.kind == TaskKind.formFocus ? amber : lightPurple),
                    const SizedBox(height: 5),
                  ],
                  Text(
                    task.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: done ? faint : Colors.white,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: faint,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(detail, style: TextStyle(color: muted, fontSize: 12, height: 1.35)),
                  ],
                ],
              ),
            ),
            if (opensSomething && !done)
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 2),
                child: Icon(Icons.chevron_right, color: faint),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  final DateTime now;

  const _WeekCard({required this.now});

  @override
  Widget build(BuildContext context) {
    final profile = store.profile!;
    final monday = weekStart(now);
    final today = dateOnly(now);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return AppCard(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Weekly training', style: TextStyle(fontWeight: FontWeight.bold)),
              Text(
                '${store.sessionsDoneInWeek(now)}/${profile.daysPerWeek}',
                style: const TextStyle(color: lightPurple, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                () {
                  final day = monday.add(Duration(days: i));
                  final training = isTrainingDay(day, profile);
                  final kept = store.dayKept(day);
                  final isToday = day == today;
                  // Days before the athlete signed up were never theirs to miss.
                  final beforeStart = day.isBefore(dateOnly(profile.startedAt));
                  final missed = training && !kept && day.isBefore(today) && !beforeStart;

                  final Color fill;
                  final Widget icon;
                  if (kept) {
                    fill = training ? green : green.withValues(alpha: .25);
                    icon = Icon(Icons.check, size: 18, color: training ? Colors.white : green);
                  } else if (beforeStart) {
                    fill = Colors.transparent;
                    icon = Icon(Icons.remove, size: 14, color: faint.withValues(alpha: .5));
                  } else if (!training) {
                    fill = Colors.transparent;
                    icon = Icon(Icons.bedtime_outlined, size: 16, color: faint);
                  } else {
                    fill = hairline;
                    icon = Icon(
                      missed ? Icons.close : Icons.circle_outlined,
                      size: missed ? 15 : 16,
                      color: missed ? coral.withValues(alpha: .7) : faint,
                    );
                  }

                  return Column(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: fill,
                          shape: BoxShape.circle,
                          border: isToday ? Border.all(color: lightPurple, width: 2) : null,
                        ),
                        child: icon,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        letters[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isToday ? Colors.white : faint,
                        ),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoachNote extends StatelessWidget {
  final DateTime now;

  const _CoachNote({required this.now});

  @override
  Widget build(BuildContext context) {
    final insights = coachBriefing(store, now: now);
    // Lead with technique when there's something specific to fix.
    final insight = insights.length > 2 && store.latestReport?.priority != null ? insights[1] : insights.first;

    return AppCard(
      onTap: () => homeTab.value = 3,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(insight.icon, color: insight.color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(insight.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(
                  insight.body,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ask your coach →',
                  style: TextStyle(color: lightPurple, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
