import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportiva/data/store.dart';
import 'package:sportiva/main.dart';
import 'package:sportiva/models/athlete.dart';
import 'package:sportiva/nav.dart';
import 'package:sportiva/screens/analyze_tab.dart';
import 'package:sportiva/screens/coach_tab.dart';
import 'package:sportiva/screens/progress_tab.dart';
import 'package:sportiva/screens/report_screen.dart';
import 'package:sportiva/screens/today_tab.dart';
import 'package:sportiva/theme.dart';

/// A tall phone, so the long screens lay out the way they do on a device.
Future<void> usePhoneScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// Scrolls [tab]'s list until [target] is built and on screen.
Future<void> reveal(WidgetTester tester, Finder target, Type tab) async {
  final list = find.descendant(of: find.byType(tab), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(target, 250, scrollable: list);
  await tester.pumpAndSettle();
}

/// A small phone (360 dp wide), narrower than the emulator the app was
/// first checked on.
Future<void> useNarrowPhoneScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// The real-phone report that exposed the narrow-screen overflow.
FormReport drillReport(DateTime date) => FormReport(
      date: date,
      disciplineId: 'ath_100',
      score: 74,
      confidence: .8,
      seconds: 5.1,
      frames: 61,
      checks: const [
        FormCheck(id: 'cadence', title: 'Stride rate', value: 133, unit: ' steps/min', lo: 235, hi: 310, score: 0,
            finding: 'Your turnover is about 133 steps/min.', cue: 'Quick, light contacts.', drill: 'Fast-leg drill 3 × 20m'),
        FormCheck(id: 'knee_drive', title: 'Knee drive', value: 65, unit: '°', lo: 65, hi: 95, score: 100,
            finding: 'A full, powerful knee drive.', cue: 'Keep punching the knee.', drill: 'A-skips 2 × 20m'),
        FormCheck(id: 'heel_recovery', title: 'Heel recovery', value: 86, unit: '°', lo: 25, hi: 70, score: 54,
            finding: 'Your recovery leg stays about 86° open.', cue: 'Snap the heel up.', drill: 'Butt-kick step-overs 3 × 20m'),
        FormCheck(id: 'posture', title: 'Posture', value: 1, unit: '°', lo: 2, hi: 14, score: 95,
            finding: 'Your trunk sits at about 1°.', cue: 'Lean from the ankles.', drill: 'Wall drives'),
      ],
    );

AthleteProfile sprinter(DateTime startedAt) => AthleteProfile(
      name: 'Asha',
      disciplineId: 'ath_100',
      baseline: 12.80,
      goal: 12.20,
      experience: Experience.intermediate,
      daysPerWeek: 5,
      startedAt: startedAt,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.resetAll();
    homeTab.value = 0;
    coachDraft.value = null;
  });

  testWidgets('a new athlete can set up a profile and lands on Today', (tester) async {
    await usePhoneScreen(tester);
    await tester.pumpWidget(const SportivaApp());

    expect(find.text('SPORTIVA'), findsOneWidget);
    await tester.tap(find.text('Build My Athlete Profile'));
    await tester.pumpAndSettle();

    expect(find.text('What do you compete in?'), findsOneWidget);
    await tester.tap(find.text('Athletics'));
    await tester.pumpAndSettle();

    // 100m is preselected with a default target.
    expect(find.text('Run 100m in 12.20s'), findsOneWidget);
    await tester.tap(find.text('200m Sprint'));
    await tester.pumpAndSettle();
    expect(find.text('Run 200m in 25.40s'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Tell us where you are now.'), findsOneWidget);
    await tester.tap(find.text('Build My Plan'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Let\'s build your next level'), findsOneWidget);
    expect(find.textContaining('An estimate based on the starting profile'), findsOneWidget);
    await tester.tap(find.text('Start Training'));
    await tester.pumpAndSettle();

    expect(store.profile!.disciplineId, 'ath_200');
    expect(store.results, hasLength(1));
    expect(find.text('Your performance'), findsOneWidget);
    expect(find.text('26.50s'), findsOneWidget);
  });

  testWidgets('a result that already beats the goal is rejected in setup', (tester) async {
    await usePhoneScreen(tester);
    await tester.pumpWidget(const SportivaApp());
    await tester.tap(find.text('Build My Athlete Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Athletics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '11.9');
    await tester.tap(find.text('Build My Plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('already meets your goal'), findsOneWidget);
    expect(find.text('Tell us where you are now.'), findsOneWidget);
  });

  testWidgets('ticking every goal completes the day', (tester) async {
    await usePhoneScreen(tester);
    final now = DateTime.now();
    await store.startProfile(sprinter(now));
    await tester.pumpWidget(const SportivaApp());
    await tester.pumpAndSettle();

    final plan = store.today;
    expect(find.text(plan.title), findsWidgets);
    expect(store.dayKept(now), isFalse);

    for (final task in plan.coreTasks) {
      final row = find.text(task.title);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }
    expect(store.dayKept(now), isTrue);
    expect(store.streak, 1);
  });

  testWidgets('every tab renders with data in it', (tester) async {
    await usePhoneScreen(tester);
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 56));
    await store.startProfile(sprinter(start));
    for (var week = 1; week <= 8; week++) {
      await store.addResult(ResultEntry(
        date: start.add(Duration(days: week * 7)),
        value: 12.80 - .04 * week,
      ));
    }
    await store.addReport(FormReport(
      date: now.subtract(const Duration(days: 1)),
      disciplineId: 'ath_100',
      score: 71,
      confidence: .9,
      seconds: 2.4,
      frames: 40,
      checks: const [
        FormCheck(id: 'knee_drive', title: 'Knee drive', value: 52, unit: '°', lo: 65, hi: 95, score: 57,
            finding: 'Your knees are coming up to 52°.', cue: 'Punch the knee up.', drill: 'A-skips 3 × 20m'),
        FormCheck(id: 'posture', title: 'Posture', value: 8, unit: '°', lo: 2, hi: 14, score: 100,
            finding: 'Tall and stable.', cue: 'Stay tall.', drill: 'Wicket runs'),
      ],
    ));

    await tester.pumpWidget(const SportivaApp());
    await tester.pumpAndSettle();
    expect(find.text('Your performance'), findsOneWidget);
    expect(find.textContaining('Estimated'), findsWidgets);

    await tester.tap(find.text('Analyze'));
    await tester.pumpAndSettle();
    expect(find.text('Form analysis'), findsOneWidget);
    await reveal(tester, find.text('LATEST ANALYSIS'), AnalyzeTab);
    await reveal(tester, find.text('Solid base, clear fixes'), AnalyzeTab);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Your progress'), findsOneWidget);
    await reveal(tester, find.text('ESTIMATED TIME TO GOAL'), ProgressTab);
    await reveal(tester, find.textContaining('your own 9 results'), ProgressTab);

    await tester.tap(find.text('Coach'));
    await tester.pumpAndSettle();
    expect(find.text('Your coach'), findsOneWidget);
    await reveal(tester, find.text('Fix first: Knee drive'), CoachTab);
    // No API key in tests, so the chat offers to connect instead.
    await reveal(tester, find.text('Switch on AI coaching'), CoachTab);
  });

  testWidgets('a form report with long units fits a narrow phone', (tester) async {
    await useNarrowPhoneScreen(tester);
    final now = DateTime.now();
    await store.startProfile(sprinter(now.subtract(const Duration(days: 3))));
    final report = drillReport(now);
    await store.addReport(report);

    await tester.pumpWidget(MaterialApp(
      theme: buildSportivaTheme(),
      home: ReportScreen(report: report, fresh: true),
    ));
    await tester.pumpAndSettle();

    // Any overflow fails the test on its own; these confirm the content is there.
    expect(find.text('133 steps/min'), findsOneWidget);
    expect(find.text('target 235–310 steps/min'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1500));
    await tester.pumpAndSettle();
  });

  testWidgets('every tab fits a narrow phone', (tester) async {
    await useNarrowPhoneScreen(tester);
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 56));
    await store.startProfile(sprinter(start));
    for (var week = 1; week <= 8; week++) {
      await store.addResult(ResultEntry(date: start.add(Duration(days: week * 7)), value: 12.80 - .04 * week));
    }
    await store.addReport(drillReport(now.subtract(const Duration(days: 1))));

    await tester.pumpWidget(const SportivaApp());
    await tester.pumpAndSettle();
    for (final (label, tab) in const [
      ('Today', TodayTab),
      ('Analyze', AnalyzeTab),
      ('Progress', ProgressTab),
      ('Coach', CoachTab),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final list = find.descendant(of: find.byType(tab), matching: find.byType(Scrollable)).first;
      // Scroll the whole tab so every card is laid out at this width.
      for (var i = 0; i < 12; i++) {
        await tester.drag(list, const Offset(0, -500));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('logging a result updates the latest value', (tester) async {
    await usePhoneScreen(tester);
    await store.startProfile(sprinter(DateTime.now().subtract(const Duration(days: 3))));
    homeTab.value = 2;
    await tester.pumpWidget(const SportivaApp());
    await tester.pumpAndSettle();

    await reveal(tester, find.text('Log a result'), ProgressTab);
    await tester.tap(find.text('Log a result'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '12.61');
    await tester.tap(find.text('Save result'));
    await tester.pumpAndSettle();

    expect(store.results, hasLength(2));
    expect(store.latestValue, 12.61);
    expect(find.textContaining('New personal best'), findsOneWidget);
  });
}
