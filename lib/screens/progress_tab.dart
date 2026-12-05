import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/plan.dart';
import '../logic/projection.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../nav.dart';
import '../theme.dart';
import '../widgets/progress_chart.dart';
import '../widgets/stat_tile.dart';
import '../widgets/store_builder.dart';
import 'settings_screen.dart';

String _fullDate(DateTime d) => '${d.day} ${monthName(d.month)} ${d.year}';

/// "0.03s", "0.4%", "1.2 km/h" gained per week at the projected rate.
String _perWeek(Discipline d, Projection p) {
  final amount = (p.level * p.weeklyRate).abs();
  final digits = amount < .1 ? 2 : (amount < 10 ? 1 : 0);
  final suffix = d.clock ? 's' : (d.unit == 'km/h' ? ' km/h' : d.unit);
  return '${amount.toStringAsFixed(digits)}$suffix';
}

class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreBuilder(builder: (context) {
      final now = DateTime.now();
      final profile = store.profile!;
      final d = profile.discipline;
      final p = store.projection;
      final results = store.results;
      final best = store.bestValue;

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 35),
        children: [
          Text(d.name, style: TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 7),
          const Text('Your progress', style: TextStyle(fontSize: 29, fontWeight: FontWeight.bold)),
          const SizedBox(height: 22),

          // ---- Chart
          AppCard(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: SectionLabel(
                    d.metricLabel,
                    trailing: Text(
                      d.lowerIsBetter ? 'Lower is better' : 'Higher is better',
                      style: TextStyle(color: faint, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ProgressChart(
                  results: results,
                  discipline: d,
                  goal: profile.goal,
                  projection: p,
                  height: 240,
                  now: now,
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ChartLegend(showProjection: p.status == TrendStatus.improving),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ---- ETA
          _EtaCard(profile: profile, projection: p, now: now),
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(child: StatTile(Icons.flag_outlined, d.format(profile.baseline), 'Started at')),
              const SizedBox(width: 12),
              Expanded(child: StatTile(Icons.emoji_events_outlined, d.format(best), 'Personal best')),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  d.lowerIsBetter ? Icons.trending_down : Icons.trending_up,
                  d.formatDelta(best - profile.baseline),
                  'Change',
                  color: d.isBetter(best, profile.baseline) ? green : lightPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Log a result',
            icon: Icons.add,
            onPressed: () => showLogResultSheet(context),
          ),
          const SizedBox(height: 26),

          // ---- Results
          SectionLabel(
            'Results',
            trailing: Text('${results.length} logged', style: TextStyle(color: faint, fontSize: 12)),
          ),
          const SizedBox(height: 12),
          _ResultsCard(results: results, discipline: d, goal: profile.goal, now: now),
          const SizedBox(height: 26),

          // ---- Plan
          const SectionLabel('Training plan'),
          const SizedBox(height: 12),
          _PlanCard(profile: profile, now: now),
        ],
      );
    });
  }
}

class _EtaCard extends StatelessWidget {
  final AthleteProfile profile;
  final Projection projection;
  final DateTime now;

  const _EtaCard({required this.profile, required this.projection, required this.now});

  @override
  Widget build(BuildContext context) {
    final d = profile.discipline;
    final p = projection;
    final goalText = d.format(profile.goal);

    Widget frame({
      required IconData icon,
      required Color color,
      required String headline,
      required String sub,
      required List<Widget> body,
    }) {
      return AppCard(
        color: cardColor2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionLabel('Estimated time to goal'),
            const SizedBox(height: 14),
            Row(
              children: [
                IconBadge(icon, color: color, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(headline,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.1)),
                      const SizedBox(height: 3),
                      Text(sub, style: TextStyle(color: muted, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...body,
          ],
        ),
      );
    }

    Widget line(String text, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: TextStyle(fontSize: 13, height: 1.4, color: color)),
        );

    switch (p.status) {
      case TrendStatus.improving:
        return frame(
          icon: Icons.event_available,
          color: green,
          headline: _fullDate(p.eta!),
          sub: '${describeWeeks(p.weeksFrom(now))} from now',
          body: [
            _FactRow('Likely window',
                '${shortDate(p.etaEarly!, now: now)} – ${shortDate(p.etaLate!, now: now)}'),
            _FactRow('Current level', d.format(p.level)),
            _FactRow('Rate of progress', '${_perWeek(d, p)} a week'),
            const SizedBox(height: 10),
            _EvidenceMeter(p.evidence),
            const SizedBox(height: 10),
            Text(
              p.fromOwnTrend
                  ? 'Based on the trend in your own ${p.resultCount} results, weighted toward the most recent.'
                  : 'An estimate based on the starting profile. Actual progress depends on training, recovery and individual response. It shifts to your own trend as you log results — ${p.resultCount} so far.',
              style: TextStyle(color: faint, fontSize: 11, height: 1.4),
            ),
          ],
        );
      case TrendStatus.reached:
        return frame(
          icon: Icons.emoji_events,
          color: green,
          headline: 'Goal reached',
          sub: 'You hit $goalText on ${_fullDate(p.eta!)}',
          body: [
            line('Time for the next level. Set a new target and Sportiva will rebuild your estimate around it.'),
            const SizedBox(height: 4),
            PrimaryButton(
              label: 'Set a new goal',
              height: 48,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        );
      case TrendStatus.stalled:
        return frame(
          icon: Icons.trending_flat,
          color: amber,
          headline: 'No estimate yet',
          sub: 'Your results have levelled off',
          body: [
            line('Your last ${p.resultCount} results sit around ${d.format(p.level)}, so there\'s no trend to project. '
                'A date will come back as soon as results start moving toward $goalText again.'),
            _AskCoachLink('Why has my progress stalled, and what should I change?'),
          ],
        );
      case TrendStatus.declining:
        return frame(
          icon: Icons.trending_down,
          color: coral,
          headline: 'No estimate yet',
          sub: 'Recent results are moving away from the goal',
          body: [
            line('That is usually accumulated fatigue rather than lost fitness. Take two easy days, then test again when you\'re fresh.'),
            _AskCoachLink('My results are getting worse. What should I do this week?'),
          ],
        );
      case TrendStatus.distant:
        return frame(
          icon: Icons.hourglass_bottom,
          color: amber,
          headline: 'More than 3 years',
          sub: 'at ${_perWeek(d, p)} a week',
          body: [
            line('$goalText is a long way from ${d.format(p.level)} at this rate. A nearer milestone gives you something to hit this season — you can change your goal in Settings.'),
          ],
        );
    }
  }
}

class _FactRow extends StatelessWidget {
  final String label;
  final String value;

  const _FactRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: muted, fontSize: 13)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

/// How much of the estimate comes from the athlete's own results.
class _EvidenceMeter extends StatelessWidget {
  final double evidence;

  const _EvidenceMeter(this.evidence);

  @override
  Widget build(BuildContext context) {
    final label = evidence >= .75
        ? 'High'
        : evidence >= .4
            ? 'Medium'
            : 'Low';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Confidence in this date', style: TextStyle(color: muted, fontSize: 13)),
            ),
            const SizedBox(width: 12),
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            // A sliver stays visible so the bar never looks broken at zero.
            value: evidence.clamp(.06, 1.0),
            minHeight: 6,
            backgroundColor: hairline,
            valueColor: const AlwaysStoppedAnimation<Color>(lightPurple),
          ),
        ),
      ],
    );
  }
}

class _AskCoachLink extends StatelessWidget {
  final String question;

  const _AskCoachLink(this.question);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => askCoach(context, question),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Text(
          'Ask your coach about this →',
          style: TextStyle(color: lightPurple, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
    );
  }
}

class _ResultsCard extends StatelessWidget {
  final List<ResultEntry> results;
  final Discipline discipline;
  final double goal;
  final DateTime now;

  const _ResultsCard({
    required this.results,
    required this.discipline,
    required this.goal,
    required this.now,
  });

  Future<void> _confirmDelete(BuildContext context, ResultEntry r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this result?'),
        content: Text(
          '${discipline.format(r.value)} on ${shortDate(r.date, now: now)} will be removed and your estimate recalculated.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: coral)),
          ),
        ],
      ),
    );
    if (ok == true) await store.removeResult(r);
  }

  @override
  Widget build(BuildContext context) {
    final d = discipline;
    const maxShown = 30;
    // Newest first, each paired with the result before it in time.
    final oldestShown = results.length > maxShown ? results.length - maxShown : 0;
    final rows = <(ResultEntry, ResultEntry?)>[
      for (var i = results.length - 1; i >= oldestShown; i--)
        (results[i], i > 0 ? results[i - 1] : null),
    ];

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            () {
              final (r, previous) = rows[i];
              final delta = previous == null ? null : r.value - previous.value;
              final better = previous != null && d.isBetter(r.value, previous.value);
              final hit = d.reached(r.value, goal);
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: i == rows.length - 1 ? null : Border(bottom: BorderSide(color: hairline)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${weekdayName(r.date)} ${shortDate(r.date, now: now)}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          if (r.note.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              r.note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hit) ...[
                              const Icon(Icons.emoji_events, color: green, size: 15),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              d.format(r.value),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        if (delta != null && delta != 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            d.formatDelta(delta),
                            style: TextStyle(
                              color: better ? green : coral,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (results.length > 1)
                      IconButton(
                        tooltip: 'Delete result',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _confirmDelete(context, r),
                        icon: Icon(Icons.delete_outline, size: 19, color: faint),
                      ),
                  ],
                ),
              );
            }(),
          if (results.length > maxShown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Showing the latest $maxShown of ${results.length}',
                style: TextStyle(color: faint, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final AthleteProfile profile;
  final DateTime now;

  const _PlanCard({required this.profile, required this.now});

  @override
  Widget build(BuildContext context) {
    final phase = phaseFor(now, profile.startedAt);
    final today = store.planForDay(now);
    return AppCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TrainingPlanScreen()),
      ),
      child: Row(
        children: [
          const IconBadge(Icons.calendar_month_outlined),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phase ${phase.number} · ${phase.name}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Text(
                  'Week ${phase.weekInPhase} of 4 · ${profile.daysPerWeek} sessions a week · today: ${today.title}',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.35),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: faint),
        ],
      ),
    );
  }
}

// ============================================================
// LOG A RESULT
// ============================================================

Future<void> showLogResultSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => const _LogResultSheet(),
  );
}

class _LogResultSheet extends StatefulWidget {
  const _LogResultSheet();

  @override
  State<_LogResultSheet> createState() => _LogResultSheetState();
}

class _LogResultSheetState extends State<_LogResultSheet> {
  final _value = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    final profile = store.profile!;
    final d = profile.discipline;
    final value = d.parse(_value.text);
    final problem = d.validate(value);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    final now = DateTime.now();
    final isToday = _date == dateOnly(now);
    final previousBest = store.bestValue;
    final wasReached = d.reached(previousBest, profile.goal);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await store.addResult(ResultEntry(
      // Midday for back-dated results keeps them clear of day boundaries.
      date: isToday ? now : _date.add(const Duration(hours: 12)),
      value: value!,
      note: _note.text.trim(),
    ));

    final String message;
    if (!wasReached && d.reached(value, profile.goal)) {
      message = 'Goal reached — ${d.format(value)}! 🎉';
    } else if (d.isBetter(value, previousBest)) {
      message = 'New personal best: ${d.format(value)}';
    } else {
      message = 'Result logged. Your estimate has been updated.';
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final d = store.profile!.discipline;
    final now = DateTime.now();
    final isToday = _date == dateOnly(now);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: hairline, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Log a result', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'Your ${d.metricLabel.toLowerCase()} from a test, race or timed session.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _value,
                autofocus: true,
                keyboardType: d.clock
                    ? TextInputType.datetime
                    : const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  fillColor: cardColor2,
                  labelText: d.metricLabel,
                  hintText: d.format(store.latestValue, withUnit: false),
                  suffixText: d.inputHint,
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                radius: 18,
                color: cardColor2,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: _pickDate,
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 18, color: lightPurple),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isToday ? 'Today' : '${weekdayName(_date)} ${_fullDate(_date)}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text('Change', style: TextStyle(color: muted, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                decoration: const InputDecoration(
                  fillColor: cardColor2,
                  hintText: 'Note (optional) — conditions, how it felt',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(label: 'Save result', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// TRAINING PLAN (WEEK VIEW)
// ============================================================

class TrainingPlanScreen extends StatefulWidget {
  const TrainingPlanScreen({super.key});

  @override
  State<TrainingPlanScreen> createState() => _TrainingPlanScreenState();
}

class _TrainingPlanScreenState extends State<TrainingPlanScreen> {
  /// Weeks from the current one.
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Training plan')),
      body: StoreBuilder(builder: (context) {
        final now = DateTime.now();
        final today = dateOnly(now);
        final profile = store.profile!;
        final monday = weekStart(now).add(Duration(days: 7 * _offset));
        final phase = phaseFor(monday, profile.startedAt);
        final week = weekPlan(
          monday,
          profile,
          latestReport: store.latestReport,
          results: store.results,
        );
        final sunday = monday.add(const Duration(days: 6));
        final firstWeek = weekStart(profile.startedAt);

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 35),
          children: [
            AppCard(
              color: cardColor2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionLabel('Phase ${phase.number} · ${phase.weeksLabel}'),
                  const SizedBox(height: 8),
                  Text(phase.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(
                    switch (phase.name) {
                      'Foundation' =>
                        'Learn the sessions and build the base. Hit every session; don\'t chase numbers yet.',
                      'Build' => 'One more rep or set on the key sessions. This is where the fitness is made.',
                      _ => 'Volume comes back down so quality goes up. Test when you\'re fresh.',
                    },
                    style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous week',
                  onPressed: monday.isAfter(firstWeek) ? () => setState(() => _offset--) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        _offset == 0
                            ? 'This week'
                            : _offset == 1
                                ? 'Next week'
                                : _offset == -1
                                    ? 'Last week'
                                    : 'Week ${phase.week}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${shortDate(monday, now: now)} – ${shortDate(sunday, now: now)}',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Next week',
                  onPressed: _offset < 12 ? () => setState(() => _offset++) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final day in week) ...[
              _PlanDayCard(day: day, isToday: day.date == today, kept: store.dayKept(day.date)),
              const SizedBox(height: 12),
            ],
          ],
        );
      }),
    );
  }
}

class _PlanDayCard extends StatelessWidget {
  final DayPlan day;
  final bool isToday;
  final bool kept;

  const _PlanDayCard({required this.day, required this.isToday, required this.kept});

  @override
  Widget build(BuildContext context) {
    final accent = kept ? green : (day.isRest ? faint : lightPurple);
    return AppCard(
      borderColor: isToday ? purple : null,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(kept ? Icons.check : day.icon, color: accent, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weekdayName(day.date)} ${day.date.day} ${monthName(day.date.month)}'.toUpperCase(),
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(day.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              if (isToday) const Pill('Today'),
            ],
          ),
          const SizedBox(height: 12),
          for (final task in day.tasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: 10),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: day.isRest ? muted : Colors.white.withValues(alpha: .9),
                      ),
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
