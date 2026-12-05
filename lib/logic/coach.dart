import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../theme.dart';
import 'plan.dart';
import 'projection.dart';

/// One card of coaching, generated on the device from the athlete's data.
class Insight {
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const Insight(this.icon, this.color, this.title, this.body);
}

String _changePerWeek(Discipline d, Projection p) {
  final perWeek = p.level * p.weeklyRate;
  final shown = perWeek.abs().toStringAsFixed(perWeek.abs() < .1 ? 2 : (d.decimals == 0 ? 1 : d.decimals));
  final unit = d.clock ? 's' : (d.unit == 'km/h' ? ' km/h' : d.unit);
  return '$shown$unit';
}

String _stallAdvice(Movement m) => switch (m) {
      Movement.sprint =>
        'Change the stimulus: make one session a true max-velocity day with full recoveries, and take a complete rest day before you next test.',
      Movement.distanceRun =>
        'Change the stimulus: swap one easy run for intervals at goal pace, and test when you\'re fresh, not at the end of a hard week.',
      Movement.shot =>
        'Change the practice: fewer shots, each one tracked. Fix the top item from your form check before adding volume.',
      Movement.bowling || Movement.serve =>
        'Speed comes from the legs and trunk. Add the power session if you\'ve been skipping it, and fix the top item from your form check.',
      Movement.none =>
        'Change the stimulus: add a race-pace set with full rest, and test when you\'re fresh.',
    };

/// The coach's read on where the athlete stands today.
List<Insight> coachBriefing(AppStore s, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final profile = s.profile!;
  final d = profile.discipline;
  final p = s.projection;
  final out = <Insight>[];

  // --- Goal -----------------------------------------------------------
  final goalText = d.format(profile.goal);
  switch (p.status) {
    case TrendStatus.reached:
      out.add(Insight(
        Icons.emoji_events,
        green,
        'Goal reached',
        'You hit $goalText on ${shortDate(p.eta!, now: today)}. Set your next target in Settings and we\'ll build toward it.',
      ));
    case TrendStatus.improving:
      final weeks = describeWeeks(p.weeksFrom(today));
      final basis = p.fromOwnTrend
          ? 'That\'s from your own ${p.resultCount} results.'
          : 'That\'s still mostly an estimate from your starting profile — it sharpens with every result you log.';
      out.add(Insight(
        Icons.flag,
        lightPurple,
        'On track for ${shortDate(p.eta!, now: today)}',
        'You\'re at ${d.format(p.level)} and gaining about ${_changePerWeek(d, p)} a week, which puts $goalText $weeks away. $basis',
      ));
    case TrendStatus.stalled:
      out.add(Insight(
        Icons.trending_flat,
        amber,
        'Progress has flattened',
        'Your recent results are level at about ${d.format(p.level)}. ${_stallAdvice(d.movement)}',
      ));
    case TrendStatus.declining:
      out.add(Insight(
        Icons.trending_down,
        coral,
        'Results are slipping',
        'Your recent results are moving away from $goalText. That\'s usually fatigue, not lost fitness: take two easy days, sleep, then retest fresh.',
      ));
    case TrendStatus.distant:
      out.add(Insight(
        Icons.hourglass_bottom,
        amber,
        'The goal is far off at this rate',
        'At your current pace $goalText is more than three years away. Pick a nearer milestone in Settings, or train more days a week if you can recover from it.',
      ));
  }

  // --- Technique ------------------------------------------------------
  if (d.movement != Movement.none) {
    final report = s.latestReport;
    if (report == null) {
      out.add(const Insight(
        Icons.videocam_outlined,
        lightPurple,
        'No form check yet',
        'Ten seconds on camera in the Analyze tab shows the one thing costing you the most. I\'ll turn it into a daily drill.',
      ));
    } else {
      final age = dateOnly(today).difference(dateOnly(report.date)).inDays;
      final stale = age >= 7 ? ' That check is $age days old — film a new one to see if it has moved.' : '';
      final fix = report.priority;
      if (fix == null) {
        out.add(Insight(
          Icons.verified_outlined,
          green,
          'Technique is dialled in · ${report.score}/100',
          'Every check was in range on your last form check. Keep filming one a week so it stays that way.$stale',
        ));
      } else {
        out.add(Insight(
          Icons.build_circle_outlined,
          checkColor(fix),
          'Fix first: ${fix.title}',
          '${fix.finding} Cue: ${fix.cue} Drill: ${fix.drill}.$stale',
        ));
      }
    }
  }

  // --- Consistency ----------------------------------------------------
  final done = s.sessionsDoneInWeek(today);
  final target = profile.daysPerWeek;
  final plan = s.planForDay(today);
  final streak = s.streak;
  final todayLine = plan.isRest
      ? 'Today is a rest day — recovery is where the training turns into speed.'
      : 'Today is ${plan.title}.';
  final streakLine = streak >= 2 ? ' You\'re on a $streak-day streak.' : '';
  out.add(Insight(
    Icons.local_fire_department,
    done >= target ? green : lightPurple,
    '$done of $target sessions done this week',
    '$todayLine$streakLine',
  ));

  return out;
}

/// Everything the AI coach is told about the athlete.
String coachSystemPrompt(AppStore s, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final profile = s.profile!;
  final d = profile.discipline;
  final p = s.projection;
  final b = StringBuffer();

  b.writeln(
    'You are the coach inside Sportiva, a sports performance app. You are talking with one athlete, and everything the app knows about them is below.',
  );
  b.writeln();
  b.writeln('How to coach:');
  b.writeln(
    '- Be specific to this athlete. Use their numbers, their weakest form check and their plan rather than general advice.',
  );
  b.writeln(
    '- They read this on a phone, often between reps. Keep replies under about 150 words unless they ask for more. Write plain text: the app does not render Markdown, so no headings, bold or tables. Short dash lists are fine.',
  );
  b.writeln(
    '- You give training guidance, not medical advice. If they describe pain, injury or illness, tell them to stop the session and see a physio or doctor.',
  );
  b.writeln(
    '- Only use data you have. If an answer depends on something you don\'t know (how they slept, a time they haven\'t logged), ask.',
  );
  b.writeln(
    '- The app builds the daily plan. You can suggest changes, but the athlete ticks goals in the Today tab, logs results in the Progress tab and films form checks in the Analyze tab — point them there when it helps.',
  );
  b.writeln();

  b.writeln('ATHLETE');
  if (profile.name.isNotEmpty) b.writeln('Name: ${profile.name}');
  b.writeln('Sport and event: ${profile.sport.name}, ${d.name}');
  b.writeln('Experience: ${profile.experience.label} (${profile.experience.blurb.toLowerCase()})');
  b.writeln('Trains ${profile.daysPerWeek} days a week; started with Sportiva on ${shortDate(profile.startedAt, now: today)}');
  b.writeln('Goal: ${d.goalSentence(profile.goal)} (${d.lowerIsBetter ? 'lower' : 'higher'} is better)');
  b.writeln('Started at: ${d.format(profile.baseline)}');
  b.writeln("Today's date: ${weekdayName(today)} ${shortDate(today, now: today)} ${today.year}");
  b.writeln();

  b.writeln('RESULTS (${d.metricLabel}, oldest first)');
  final recent = s.results.length > 20 ? s.results.sublist(s.results.length - 20) : s.results;
  for (final r in recent) {
    b.writeln('- ${shortDate(r.date, now: today)}: ${d.format(r.value)}${r.note.isEmpty ? '' : ' (${r.note})'}');
  }
  b.writeln();

  b.writeln('PROJECTION');
  switch (p.status) {
    case TrendStatus.reached:
      b.writeln('Goal already reached.');
    case TrendStatus.improving:
      b.writeln(
        'Estimated to reach the goal around ${shortDate(p.eta!, now: today)} (${describeWeeks(p.weeksFrom(today))}; range ${shortDate(p.etaEarly!, now: today)} to ${shortDate(p.etaLate!, now: today)}). '
        '${p.fromOwnTrend ? 'Based on the trend in their own results.' : 'Mostly a typical-rate estimate for their level; too few results yet to measure their own trend.'}',
      );
    case TrendStatus.stalled:
      b.writeln('Results have plateaued around ${d.format(p.level)}; no estimate.');
    case TrendStatus.declining:
      b.writeln('Results are getting worse; no estimate.');
    case TrendStatus.distant:
      b.writeln('At the current rate the goal is more than three years away.');
  }
  b.writeln();

  final report = s.latestReport;
  if (d.movement == Movement.none) {
    b.writeln('FORM ANALYSIS: not available for this event (camera pose tracking does not work in water).');
  } else if (report == null) {
    b.writeln('FORM ANALYSIS: none recorded yet.');
  } else {
    b.writeln(
      'LATEST FORM ANALYSIS (${shortDate(report.date, now: today)}, from on-device camera pose tracking; overall ${report.score}/100)',
    );
    for (final c in report.checks) {
      b.writeln('- ${c.title}: ${c.valueText} (target ${c.rangeText}), ${c.score}/100. ${c.finding}');
    }
    final fix = report.priority;
    if (fix != null) b.writeln('Drill currently prescribed: ${fix.drill}.');
    if (report.confidence < .6) {
      b.writeln('Note: the body was clearly visible in only ${(report.confidence * 100).round()}% of that clip, so treat these numbers as rough.');
    }
  }
  b.writeln();

  final plan = s.planForDay(today);
  final phase = phaseFor(today, profile.startedAt);
  b.writeln('TRAINING');
  b.writeln('Phase ${phase.number} (${phase.name}), week ${phase.week} overall.');
  b.writeln('Today: ${plan.title}');
  for (final t in plan.tasks) {
    b.writeln('- [${s.isDone(t) ? 'done' : 'to do'}] ${t.title}');
  }
  b.writeln(
    'This week: ${s.sessionsDoneInWeek(today)} of ${profile.daysPerWeek} sessions completed. Current streak: ${s.streak} days.',
  );

  return b.toString();
}

/// Starter questions shown before the first message.
List<String> suggestedQuestions(AppStore s) {
  final fix = s.latestReport?.priority;
  return [
    'What should I focus on this week?',
    if (fix != null) 'How do I fix my ${fix.title.toLowerCase()}?',
    if (s.projection.status == TrendStatus.stalled || s.projection.status == TrendStatus.declining)
      'Why has my progress slowed?'
    else
      'How can I reach my goal sooner?',
    'How should I warm up before a test?',
  ];
}
