import 'package:flutter/material.dart';

import '../models/athlete.dart';
import '../models/sport.dart';
import '../nav.dart';
import '../theme.dart';
import '../widgets/score_widgets.dart';

String reportHeadline(int score) {
  if (score >= 85) return 'Strong mechanics';
  if (score >= 60) return 'Solid base, clear fixes';
  return 'Big gains on the table';
}

/// The result of one camera form check.
class ReportScreen extends StatelessWidget {
  final FormReport report;

  /// True when shown straight after recording.
  final bool fresh;

  const ReportScreen({super.key, required this.report, this.fresh = false});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final d = disciplineById(report.disciplineId);
    final fix = report.priority;
    final others = [
      for (final c in report.checks)
        if (c != fix) c,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Form report')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
                children: [
                  // ---- Score
                  AppCard(
                    color: cardColor2,
                    child: Row(
                      children: [
                        ScoreRing(score: report.score, size: 104, caption: 'out of 100'),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reportHeadline(report.score),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, height: 1.15),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${d.name} · ${weekdayName(report.date)} ${shortDate(report.date, now: now)}',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${report.frames} frames tracked over ${report.seconds.toStringAsFixed(1)}s',
                                style: TextStyle(color: faint, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (report.confidence < .6) ...[
                    const SizedBox(height: 12),
                    AppCard(
                      radius: 18,
                      padding: const EdgeInsets.all(14),
                      borderColor: amber.withValues(alpha: .45),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, color: amber, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Only ${(report.confidence * 100).round()}% of this clip tracked cleanly, so treat the numbers as rough. '
                              'A side-on view of your whole body in good light gives a sharper read.',
                              style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  // ---- Priority
                  if (fix != null) ...[
                    const SectionLabel('Fix this first'),
                    const SizedBox(height: 12),
                    _CheckCard(check: fix, priority: true, fresh: fresh),
                  ] else ...[
                    AppCard(
                      borderColor: green.withValues(alpha: .5),
                      child: Row(
                        children: [
                          const IconBadge(Icons.verified_outlined, color: green),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Everything is in range',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'No single fault is holding you back. Keep filming once a week so it stays that way.',
                                  style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (others.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    SectionLabel(fix == null ? 'Breakdown' : 'Everything else'),
                    const SizedBox(height: 12),
                    for (final c in others) ...[
                      _CheckCard(check: c),
                      const SizedBox(height: 12),
                    ],
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'Measured from 2D phone video with on-device pose tracking. The angles are coaching estimates, not lab measurements, and the target ranges are general guides rather than rules for every body.',
                    style: TextStyle(color: faint, fontSize: 11, height: 1.45),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: fix == null
                  ? PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(context))
                  : PrimaryButton(
                      label: 'Ask the coach how to fix it',
                      icon: Icons.forum_outlined,
                      onPressed: () => askCoach(
                        context,
                        'How do I fix my ${fix.title.toLowerCase()}? My form check measured ${fix.valueText} against a target of ${fix.rangeText}.',
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckCard extends StatelessWidget {
  final FormCheck check;
  final bool priority;
  final bool fresh;

  const _CheckCard({required this.check, this.priority = false, this.fresh = false});

  @override
  Widget build(BuildContext context) {
    final c = check;
    final color = checkColor(c);
    final needsWork = c.score < 85;

    return AppCard(
      borderColor: priority ? color.withValues(alpha: .55) : null,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(c.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              Pill(c.verdict, color: color),
            ],
          ),
          const SizedBox(height: 10),
          // Wraps, because "133 steps/min" plus its target is wider than the
          // card on a narrow phone.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                c.valueText,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: color, height: 1),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('target ${c.rangeText}', style: TextStyle(color: muted, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RangeBar(c),
          const SizedBox(height: 10),
          Text(c.finding, style: const TextStyle(fontSize: 14, height: 1.45)),
          if (needsWork) ...[
            const SizedBox(height: 12),
            _Advice(icon: Icons.record_voice_over_outlined, label: 'Cue', text: c.cue),
            const SizedBox(height: 8),
            _Advice(icon: Icons.fitness_center, label: 'Drill', text: c.drill),
          ],
          if (priority && fresh) ...[
            const SizedBox(height: 12),
            const Pill('Drill added to your daily goals', color: green, icon: Icons.check),
          ],
        ],
      ),
    );
  }
}

class _Advice extends StatelessWidget {
  final IconData icon;
  final String label;
  final String text;

  const _Advice({required this.icon, required this.label, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cardColor2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: lightPurple),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: lightPurple,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(text, style: const TextStyle(fontSize: 13, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
