import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/plan.dart';
import '../logic/projection.dart';
import '../models/athlete.dart';
import '../models/sport.dart';

/// Everything Sportiva knows about the athlete, saved on the device.
class AppStore extends ChangeNotifier {
  static const _stateKey = 'sportiva_state_v1';
  static const _apiKeyName = 'sportiva_claude_api_key';

  AthleteProfile? profile;
  List<ResultEntry> results = [];
  List<FormReport> reports = [];
  List<ChatMessage> chat = [];

  /// Day key → ids of the tasks ticked that day.
  Map<String, Set<String>> done = {};

  bool loaded = false;
  String? _apiKey;

  bool get hasProfile => profile != null;
  Discipline get discipline => profile!.discipline;

  // ---------------------------------------------------------------- load/save

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stateKey);
      if (raw != null) _restore(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      // A corrupt save shouldn't brick the app; start fresh instead.
      debugPrint('Sportiva: could not load saved state: $e');
    }
    loaded = true;
    notifyListeners();
  }

  void _restore(Map<String, dynamic> j) {
    final p = j['profile'];
    profile = p == null ? null : AthleteProfile.fromJson(Map<String, dynamic>.from(p as Map));
    results = _list(j['results'], ResultEntry.fromJson);
    reports = _list(j['reports'], FormReport.fromJson);
    chat = _list(j['chat'], ChatMessage.fromJson);
    done = {
      for (final e in ((j['done'] as Map?) ?? {}).entries)
        e.key as String: {for (final id in e.value as List) id as String},
    };
    _sortResults();
  }

  static List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) {
    if (raw is! List) return [];
    return [for (final item in raw) parse(Map<String, dynamic>.from(item as Map))];
  }

  Map<String, dynamic> _snapshot() => {
        'profile': profile?.toJson(),
        'results': results.map((r) => r.toJson()).toList(),
        'reports': reports.map((r) => r.toJson()).toList(),
        'chat': chat.map((m) => m.toJson()).toList(),
        'done': {for (final e in done.entries) e.key: e.value.toList()},
      };

  Future<void> _save() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stateKey, jsonEncode(_snapshot()));
    } catch (e) {
      debugPrint('Sportiva: could not save state: $e');
    }
  }

  void _sortResults() => results.sort((a, b) => a.date.compareTo(b.date));

  // ---------------------------------------------------------------- profile

  /// Saves a new profile and its first benchmark. Starting a different
  /// discipline clears results and reports, which wouldn't be comparable.
  Future<void> startProfile(AthleteProfile p) async {
    final sameDiscipline = profile?.disciplineId == p.disciplineId;
    profile = p;
    if (!sameDiscipline) {
      results = [];
      reports = [];
      chat = [];
      done = {};
    }
    if (results.isEmpty) {
      results = [ResultEntry(date: p.startedAt, value: p.baseline, note: 'Starting benchmark')];
    }
    await _save();
  }

  Future<void> updateProfile(AthleteProfile p) async {
    profile = p;
    await _save();
  }

  Future<void> resetAll() async {
    profile = null;
    results = [];
    reports = [];
    chat = [];
    done = {};
    await _save();
  }

  // ---------------------------------------------------------------- results

  Future<void> addResult(ResultEntry r) async {
    results.add(r);
    _sortResults();
    await _save();
  }

  Future<void> removeResult(ResultEntry r) async {
    results.remove(r);
    await _save();
  }

  double get latestValue => results.isEmpty ? profile!.baseline : results.last.value;

  double get bestValue {
    if (results.isEmpty) return profile!.baseline;
    return results.map((r) => r.value).reduce(discipline.best);
  }

  Projection get projection => project(
        discipline: discipline,
        goal: profile!.goal,
        results: results,
        experience: profile!.experience,
        daysPerWeek: profile!.daysPerWeek,
      );

  // ---------------------------------------------------------------- reports

  FormReport? get latestReport => reports.isEmpty ? null : reports.last;

  Future<void> addReport(FormReport r) async {
    reports.add(r);
    if (reports.length > 40) reports = reports.sublist(reports.length - 40);
    await _save();
  }

  // ---------------------------------------------------------------- daily goals

  DayPlan planForDay(DateTime day) =>
      planFor(day, profile!, latestReport: latestReport, results: results);

  DayPlan get today => planForDay(DateTime.now());

  bool isDone(PlanTask task) {
    final day = task.id.split('|').first;
    if (done[day]?.contains(task.id) ?? false) return true;
    // Two tasks tick themselves when the athlete does the thing in-app.
    if (task.kind == TaskKind.test) {
      return results.any((r) => dayKey(r.date) == day && r.note != 'Starting benchmark');
    }
    if (task.kind == TaskKind.formCheck) {
      return reports.any((r) => dayKey(r.date) == day);
    }
    return false;
  }

  Future<void> toggleTask(PlanTask task) async {
    final day = task.id.split('|').first;
    final set = done.putIfAbsent(day, () => {});
    if (!set.remove(task.id)) set.add(task.id);
    if (set.isEmpty) done.remove(day);
    await _save();
  }

  /// All core tasks for [day] are ticked.
  bool dayKept(DateTime day) {
    final ids = coreTaskIds(day, profile!);
    final ticked = done[dayKey(day)] ?? const <String>{};
    return ids.isNotEmpty && ids.every(ticked.contains);
  }

  /// Consecutive kept days. Today only counts once it's complete, so an
  /// unfinished today doesn't break a streak that ran through yesterday.
  int get streak {
    if (profile == null) return 0;
    var day = dateOnly(DateTime.now());
    if (!dayKept(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (count < 3650 && dayKept(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// Training sessions fully completed in the week containing [anyDay].
  int sessionsDoneInWeek(DateTime anyDay) {
    final monday = weekStart(anyDay);
    var count = 0;
    for (var i = 0; i < 7; i++) {
      final day = monday.add(Duration(days: i));
      if (isTrainingDay(day, profile!) && dayKept(day)) count++;
    }
    return count;
  }

  int get totalSessionsDone {
    if (profile == null) return 0;
    var count = 0;
    for (final key in done.keys) {
      final day = DateTime.tryParse(key);
      if (day != null && isTrainingDay(day, profile!) && dayKept(day)) count++;
    }
    return count;
  }

  // ---------------------------------------------------------------- coach chat

  Future<void> setChat(List<ChatMessage> messages) async {
    chat = messages.length > 60 ? messages.sublist(messages.length - 60) : messages;
    await _save();
  }

  // ---------------------------------------------------------------- API key

  /// The Claude API key lives in the platform keystore, not in the
  /// plain-text state above.
  Future<String?> apiKey() async {
    if (_apiKey != null) return _apiKey;
    try {
      _apiKey = await const FlutterSecureStorage().read(key: _apiKeyName);
    } catch (e) {
      debugPrint('Sportiva: secure storage unavailable: $e');
    }
    return _apiKey;
  }

  Future<void> setApiKey(String? key) async {
    final trimmed = key?.trim() ?? '';
    _apiKey = trimmed.isEmpty ? null : trimmed;
    try {
      const storage = FlutterSecureStorage();
      if (_apiKey == null) {
        await storage.delete(key: _apiKeyName);
      } else {
        await storage.write(key: _apiKeyName, value: _apiKey);
      }
    } catch (e) {
      debugPrint('Sportiva: could not store API key: $e');
    }
    notifyListeners();
  }
}

/// App-wide store. Screens listen to it with [ListenableBuilder].
final AppStore store = AppStore();
