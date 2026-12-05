import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/plan.dart';
import '../logic/projection.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../nav.dart';
import '../theme.dart';
import 'home_shell.dart';

/// What the athlete has chosen so far while setting up.
class OnboardingDraft {
  Sport sport;
  Discipline discipline;
  double goal;
  double current;
  Experience experience;
  int days;
  String name;

  OnboardingDraft(this.sport, {this.name = ''})
      : discipline = sport.disciplines.first,
        goal = sport.disciplines.first.defaultGoal,
        current = sport.disciplines.first.defaultCurrent,
        experience = Experience.intermediate,
        days = 4;

  AthleteProfile toProfile(DateTime now) => AthleteProfile(
        name: name.trim(),
        disciplineId: discipline.id,
        baseline: current,
        goal: goal,
        experience: experience,
        daysPerWeek: days,
        startedAt: now,
      );
}

// ============================================================
// WELCOME
// ============================================================

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: purple,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(Icons.bolt, size: 40, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text(
                'SPORTIVA',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2),
              ),
              const SizedBox(height: 14),
              const Text(
                'Train smarter.\nPerform better.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold, height: 1.15),
              ),
              const SizedBox(height: 16),
              Text(
                'Your personalized sports performance coach.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: muted),
              ),
              const SizedBox(height: 30),
              const _WelcomePoint(Icons.videocam_outlined, 'Form analysis from your phone camera'),
              const _WelcomePoint(Icons.checklist, 'Daily goals built around your event'),
              const _WelcomePoint(Icons.show_chart, 'A clear estimate of when you\'ll hit your goal'),
              const Spacer(),
              PrimaryButton(
                label: 'Build My Athlete Profile',
                height: 58,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SportSelectionScreen()),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Built for athletes, not just workouts.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePoint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _WelcomePoint(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: lightPurple),
          const SizedBox(width: 10),
          Flexible(
            child: Text(text, style: TextStyle(color: muted, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// "2 of 4" with a segmented bar.
class _StepHeader extends StatelessWidget {
  final int step;

  const _StepHeader(this.step);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 4; i++)
          Container(
            width: 26,
            height: 4,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: i <= step ? purple : hairline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 4),
        Text(
          '$step of 4',
          style: const TextStyle(color: lightPurple, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ],
    );
  }
}

// ============================================================
// 1 · SPORT
// ============================================================

class SportSelectionScreen extends StatelessWidget {
  /// Carried over when an existing athlete changes sport.
  final String name;

  const SportSelectionScreen({super.key, this.name = ''});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose your sport')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _StepHeader(1),
              const SizedBox(height: 16),
              const Text(
                'What do you compete in?',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Sportiva will personalize your performance pathway.',
                style: TextStyle(color: muted, fontSize: 14),
              ),
              const SizedBox(height: 25),
              Expanded(
                child: GridView.builder(
                  itemCount: sportsCatalog.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 1.05,
                  ),
                  itemBuilder: (context, index) {
                    final sport = sportsCatalog[index];
                    return AppCard(
                      radius: 20,
                      borderColor: hairline,
                      padding: const EdgeInsets.all(12),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GoalScreen(draft: OnboardingDraft(sport, name: name)),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(sport.icon, size: 42, color: sport.color),
                          const SizedBox(height: 14),
                          Text(
                            sport.name,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            sport.disciplines.length == 1
                                ? sport.disciplines.first.name
                                : '${sport.disciplines.length} events',
                            style: TextStyle(color: faint, fontSize: 11),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 2 · GOAL
// ============================================================

class GoalScreen extends StatefulWidget {
  final OnboardingDraft draft;

  const GoalScreen({super.key, required this.draft});

  @override
  State<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends State<GoalScreen> {
  late final TextEditingController _target;
  String? _error;

  OnboardingDraft get draft => widget.draft;

  @override
  void initState() {
    super.initState();
    _target = TextEditingController(text: draft.discipline.format(draft.goal, withUnit: false));
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  void _pick(Discipline d) {
    setState(() {
      draft.discipline = d;
      draft.goal = d.defaultGoal;
      draft.current = d.defaultCurrent;
      _target.text = d.format(d.defaultGoal, withUnit: false);
      _error = null;
    });
  }

  void _continue() {
    final d = draft.discipline;
    final value = d.parse(_target.text);
    final problem = d.validate(value);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    draft.goal = value!;
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AssessmentScreen(draft: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = draft.discipline;
    final parsed = d.parse(_target.text);
    final preview = d.validate(parsed) == null ? d.goalSentence(parsed!) : d.goalSentence(d.defaultGoal);

    return Scaffold(
      appBar: AppBar(title: Text(draft.sport.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
                children: [
                  const _StepHeader(2),
                  const SizedBox(height: 16),
                  const Text(
                    'What are you trying\nto achieve?',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1.15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tell Sportiva exactly what you want to improve.',
                    style: TextStyle(color: muted, fontSize: 14),
                  ),
                  const SizedBox(height: 26),
                  const SectionLabel('Your event'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final option in draft.sport.disciplines)
                        _ChoicePill(
                          label: option.name,
                          selected: option.id == d.id,
                          onTap: () => _pick(option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('Your target'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _target,
                    keyboardType: d.clock
                        ? TextInputType.datetime
                        : const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => _continue(),
                    decoration: InputDecoration(
                      labelText: 'Target ${d.metricLabel.toLowerCase()}',
                      suffixText: d.inputHint,
                      errorText: _error,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    radius: 18,
                    color: purple.withValues(alpha: .14),
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.flag, color: lightPurple),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            preview,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    d.lowerIsBetter
                        ? 'Pick a time that\'s ahead of where you are now — you can change it later.'
                        : 'Pick a mark that\'s ahead of where you are now — you can change it later.',
                    style: TextStyle(color: faint, fontSize: 12),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
              child: PrimaryButton(label: 'Continue', onPressed: _continue),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? purple : cardColor,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: selected ? Colors.white : Colors.white.withValues(alpha: .8),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 3 · ASSESSMENT
// ============================================================

class AssessmentScreen extends StatefulWidget {
  final OnboardingDraft draft;

  const AssessmentScreen({super.key, required this.draft});

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> {
  late final TextEditingController _current;
  late final TextEditingController _name;
  String? _error;

  OnboardingDraft get draft => widget.draft;

  @override
  void initState() {
    super.initState();
    _current = TextEditingController(text: draft.discipline.format(draft.current, withUnit: false));
    _name = TextEditingController(text: draft.name);
  }

  @override
  void dispose() {
    _current.dispose();
    _name.dispose();
    super.dispose();
  }

  void _build() {
    final d = draft.discipline;
    final value = d.parse(_current.text);
    var problem = d.validate(value);
    if (problem == null && d.reached(value!, draft.goal)) {
      problem = 'That already meets your goal of ${d.format(draft.goal)}. Go back and set a tougher target.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    draft.current = value!;
    draft.name = _name.text;
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AthletePlanScreen(draft: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = draft.discipline;
    return Scaffold(
      appBar: AppBar(title: Text(d.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
                children: [
                  const _StepHeader(3),
                  const SizedBox(height: 16),
                  const SectionLabel('Initial assessment'),
                  const SizedBox(height: 10),
                  const Text(
                    'Tell us where you are now.',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1.15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This gives Sportiva a starting point for your performance plan.',
                    style: TextStyle(color: muted, fontSize: 14),
                  ),
                  const SizedBox(height: 22),

                  // Current performance
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardTitle(Icons.speed, 'Current performance'),
                        const SizedBox(height: 4),
                        Text(
                          'Your best recent ${d.metricLabel.toLowerCase()}. An honest number gives a better plan.',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _current,
                          keyboardType: d.clock
                              ? TextInputType.datetime
                              : const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: InputDecoration(
                            fillColor: cardColor2,
                            suffixText: d.inputHint,
                            errorText: _error,
                            errorMaxLines: 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Experience
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardTitle(Icons.military_tech_outlined, 'Training experience'),
                        const SizedBox(height: 12),
                        for (final e in Experience.values)
                          _OptionRow(
                            title: e.label,
                            subtitle: e.blurb,
                            selected: draft.experience == e,
                            onTap: () => setState(() => draft.experience = e),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Availability
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardTitle(Icons.calendar_month_outlined, 'Training availability'),
                        const SizedBox(height: 4),
                        Text('Days you can train each week',
                            style: TextStyle(color: muted, fontSize: 12)),
                        const SizedBox(height: 14),
                        DaysPicker(
                          value: draft.days,
                          onChanged: (v) => setState(() => draft.days = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Primary focus
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardTitle(Icons.flag_outlined, 'Primary focus'),
                        const SizedBox(height: 10),
                        Text(
                          d.goalSentence(draft.goal),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Name
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardTitle(Icons.person_outline, 'What should we call you?'),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          maxLength: 24,
                          decoration: const InputDecoration(
                            fillColor: cardColor2,
                            hintText: 'First name (optional)',
                            counterText: '',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sportiva will use these inputs to create your initial performance pathway.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: faint, fontSize: 12),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
              child: PrimaryButton(label: 'Build My Plan', onPressed: _build),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  final IconData icon;
  final String text;

  const _CardTitle(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: lightPurple),
        const SizedBox(width: 10),
        Flexible(
          child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _OptionRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 16,
        color: selected ? purple.withValues(alpha: .18) : cardColor2,
        borderColor: selected ? purple : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: muted, fontSize: 12)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? lightPurple : faint,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// 2–6 training days a week.
class DaysPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const DaysPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var n = 2; n <= 6; n++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: n == 6 ? 0 : 8),
              child: Material(
                color: n == value ? purple : cardColor2,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onChanged(n),
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Text(
                        '$n',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: n == value ? Colors.white : Colors.white.withValues(alpha: .75),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ============================================================
// 4 · PLAN
// ============================================================

class AthletePlanScreen extends StatefulWidget {
  final OnboardingDraft draft;

  const AthletePlanScreen({super.key, required this.draft});

  @override
  State<AthletePlanScreen> createState() => _AthletePlanScreenState();
}

class _AthletePlanScreenState extends State<AthletePlanScreen> {
  bool _saving = false;

  Future<void> _start() async {
    if (_saving) return;
    setState(() => _saving = true);
    await store.startProfile(widget.draft.toProfile(DateTime.now()));
    if (!mounted) return;
    homeTab.value = 0;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeShell()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final d = draft.discipline;
    final now = DateTime.now();
    final profile = draft.toProfile(now);
    final projection = project(
      discipline: d,
      goal: draft.goal,
      results: [ResultEntry(date: now, value: draft.current)],
      experience: draft.experience,
      daysPerWeek: draft.days,
      now: now,
    );
    final week = weekPlan(now, profile);

    return Scaffold(
      appBar: AppBar(title: const Text('Your plan')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
                children: [
                  const _StepHeader(4),
                  const SizedBox(height: 16),
                  const SectionLabel('Your performance pathway'),
                  const SizedBox(height: 10),
                  Text(
                    draft.name.trim().isEmpty
                        ? 'Let\'s build your next level.'
                        : 'Let\'s build your next level, ${draft.name.trim()}.',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1.15),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(child: _SummaryTile('SPORT', draft.sport.name, d.name)),
                      const SizedBox(width: 10),
                      Expanded(child: _SummaryTile('CURRENT', d.format(draft.current), 'Starting point')),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SummaryTile('GOAL', d.format(draft.goal), 'Target', highlight: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  const SectionLabel('Estimated path'),
                  const SizedBox(height: 12),
                  _EstimateCard(projection: projection, discipline: d, goal: draft.goal, now: now),
                  const SizedBox(height: 24),

                  const SectionLabel('What we\'ll work on'),
                  const SizedBox(height: 12),
                  const AppCard(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Column(
                      children: [
                        _FocusItem('⚡', 'Performance development'),
                        _FocusItem('💪', 'Sport-specific strength'),
                        _FocusItem('🎯', 'Technical improvement'),
                        _FocusItem('📈', 'Progressive testing'),
                        _FocusItem('🧠', 'Recovery & consistency', last: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  const SectionLabel('Your training week'),
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Column(
                      children: [
                        for (var i = 0; i < week.length; i++)
                          _WeekRow(week[i], last: i == week.length - 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
              child: PrimaryButton(
                label: _saving ? 'Setting up…' : 'Start Training',
                onPressed: _saving ? null : _start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final bool highlight;

  const _SummaryTile(this.label, this.value, this.caption, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      color: highlight ? purple.withValues(alpha: .18) : cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: lightPurple,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 3),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: faint, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _EstimateCard extends StatelessWidget {
  final Projection projection;
  final Discipline discipline;
  final double goal;
  final DateTime now;

  const _EstimateCard({
    required this.projection,
    required this.discipline,
    required this.goal,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final p = projection;
    final String headline;
    final String detail;
    if (p.status == TrendStatus.improving && p.hasEta) {
      headline = describeWeeks(p.weeksFrom(now));
      detail =
          'Around ${shortDate(p.eta!, now: now)} · likely between ${shortDate(p.etaEarly!, now: now)} and ${shortDate(p.etaLate!, now: now)}';
    } else {
      headline = 'More than 3 years';
      detail =
          'That\'s a long way off at a typical rate of progress. You can keep it, or go back and set a nearer milestone first.';
    }

    return AppCard(
      color: cardColor2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(Icons.timeline, color: green),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${headline[0].toUpperCase()}${headline.substring(1)}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'to ${discipline.goalSentence(goal).toLowerCase()}',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(detail, style: const TextStyle(fontSize: 13, height: 1.4)),
          const SizedBox(height: 10),
          Text(
            'An estimate based on the starting profile. Actual progress depends on training, recovery and individual response.',
            style: TextStyle(color: faint, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _FocusItem extends StatelessWidget {
  final String emoji;
  final String text;
  final bool last;

  const _FocusItem(this.emoji, this.text, {this.last = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: hairline)),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  final DayPlan day;
  final bool last;

  const _WeekRow(this.day, {this.last = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              weekdayName(day.date),
              style: TextStyle(color: muted, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          Icon(day.icon, size: 18, color: day.isRest ? faint : lightPurple),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              day.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: day.isRest ? faint : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
