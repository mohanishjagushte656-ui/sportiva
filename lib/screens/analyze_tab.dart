import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/form_analysis.dart';
import '../models/athlete.dart';
import '../models/sport.dart';
import '../theme.dart';
import '../widgets/score_widgets.dart';
import '../widgets/store_builder.dart';
import 'capture_screen.dart';
import 'report_screen.dart';

class AnalyzeTab extends StatelessWidget {
  const AnalyzeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreBuilder(builder: (context) {
      final now = DateTime.now();
      final d = store.discipline;
      final reports = store.reports.reversed.toList();

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 35),
        children: [
          Text(d.name, style: TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 7),
          const Text('Form analysis', style: TextStyle(fontSize: 29, fontWeight: FontWeight.bold)),
          const SizedBox(height: 22),
          if (d.movement == Movement.none)
            const _NotAvailable()
          else ...[
            _GuideCard(movement: d.movement),
            const SizedBox(height: 24),
            if (reports.isEmpty)
              const _EmptyHistory()
            else ...[
              const SectionLabel('Latest analysis'),
              const SizedBox(height: 12),
              _LatestCard(report: reports.first, previous: reports.length > 1 ? reports[1] : null, now: now),
              if (reports.length > 1) ...[
                const SizedBox(height: 24),
                SectionLabel(
                  'History',
                  trailing: Text('${reports.length} checks', style: TextStyle(color: faint, fontSize: 12)),
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 1; i < reports.length; i++)
                        _HistoryRow(report: reports[i], now: now, last: i == reports.length - 1),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ],
      );
    });
  }
}

class _GuideCard extends StatelessWidget {
  final Movement movement;

  const _GuideCard({required this.movement});

  @override
  Widget build(BuildContext context) {
    final guide = captureGuide(movement);
    final titles = checkTitles(movement);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(Icons.videocam_outlined),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  guide.headline,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < guide.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: purple.withValues(alpha: .22),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: lightPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      guide.steps[i],
                      style: TextStyle(color: Colors.white.withValues(alpha: .88), fontSize: 14, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'WHAT GETS MEASURED',
            style: TextStyle(color: faint, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final t in titles) Pill(t)],
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Start form check',
            icon: Icons.videocam,
            onPressed: () => openFormCheck(context),
          ),
          const SizedBox(height: 10),
          Text(
            'Video is analysed on your phone and never leaves it. Only the measurements are saved.',
            textAlign: TextAlign.center,
            style: TextStyle(color: faint, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: cardColor2,
      child: Row(
        children: [
          const IconBadge(Icons.insights, color: amber),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'No form checks yet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Text(
                  'Your first check gives you a score out of 100 and the one fix worth the most. That fix becomes a drill in your daily goals.',
                  style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotAvailable extends StatelessWidget {
  const _NotAvailable();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBadge(Icons.pool, color: Color(0xFF42A5F5), size: 52),
          const SizedBox(height: 16),
          const Text(
            'Not available for swimming',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Camera pose tracking can\'t follow a body through water and splash, so Sportiva doesn\'t score swimming technique. '
            'Your daily goals, progress tracking, goal estimate and coach all work as normal.',
            style: TextStyle(color: muted, fontSize: 14, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _LatestCard extends StatelessWidget {
  final FormReport report;
  final FormReport? previous;
  final DateTime now;

  const _LatestCard({required this.report, required this.previous, required this.now});

  @override
  Widget build(BuildContext context) {
    final fix = report.priority;
    final change = previous == null ? null : report.score - previous!.score;

    return AppCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportScreen(report: report)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ScoreRing(score: report.score, size: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reportHeadline(report.score),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${weekdayName(report.date)} ${shortDate(report.date, now: now)}',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                    if (change != null && change != 0) ...[
                      const SizedBox(height: 6),
                      Pill(
                        '${change > 0 ? '+' : '−'}${change.abs()} since last check',
                        color: change > 0 ? green : coral,
                        icon: change > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: faint),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: hairline),
          const SizedBox(height: 14),
          for (final c in report.checks)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: checkColor(c), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: c == fix ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                  Text(c.valueText, style: TextStyle(color: muted, fontSize: 13)),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${c.score}',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: checkColor(c), fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          if (fix != null) ...[
            const SizedBox(height: 4),
            Text(
              'Fix first: ${fix.title.toLowerCase()} — ${fix.cue}',
              style: const TextStyle(color: lightPurple, fontWeight: FontWeight.bold, fontSize: 13, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final FormReport report;
  final DateTime now;
  final bool last;

  const _HistoryRow({required this.report, required this.now, required this.last});

  @override
  Widget build(BuildContext context) {
    final fix = report.priority;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportScreen(report: report)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: hairline)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scoreColor(report.score).withValues(alpha: .16),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                '${report.score}',
                style: TextStyle(color: scoreColor(report.score), fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weekdayName(report.date)} ${shortDate(report.date, now: now)}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    fix == null ? 'Everything in range' : 'Fix first: ${fix.title.toLowerCase()}',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: faint, size: 20),
          ],
        ),
      ),
    );
  }
}
