import 'package:flutter/material.dart';

/// Which bottom tab the home screen shows: 0 Today, 1 Analyze, 2 Progress,
/// 3 Coach.
final ValueNotifier<int> homeTab = ValueNotifier<int>(0);

/// A question waiting to be dropped into the coach's message box.
final ValueNotifier<String?> coachDraft = ValueNotifier<String?>(null);

/// Returns to the home screen on [tab], closing anything pushed above it.
void goToTab(BuildContext context, int tab) {
  homeTab.value = tab;
  Navigator.of(context).popUntil((route) => route.isFirst);
}

/// Opens the Coach tab with [question] ready to send.
void askCoach(BuildContext context, String question) {
  coachDraft.value = question;
  goToTab(context, 3);
}
