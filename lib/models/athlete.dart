import 'sport.dart';

enum Experience { beginner, intermediate, advanced }

extension ExperienceLabel on Experience {
  String get label => switch (this) {
        Experience.beginner => 'Beginner',
        Experience.intermediate => 'Intermediate',
        Experience.advanced => 'Advanced',
      };

  String get blurb => switch (this) {
        Experience.beginner => 'Under a year of structured training',
        Experience.intermediate => '1–3 years of regular training',
        Experience.advanced => '3+ years, competing regularly',
      };
}

class AthleteProfile {
  final String name;
  final String disciplineId;

  /// Where the athlete started (first benchmark).
  final double baseline;
  final double goal;
  final Experience experience;
  final int daysPerWeek;
  final DateTime startedAt;

  const AthleteProfile({
    required this.name,
    required this.disciplineId,
    required this.baseline,
    required this.goal,
    required this.experience,
    required this.daysPerWeek,
    required this.startedAt,
  });

  Discipline get discipline => disciplineById(disciplineId);
  Sport get sport => sportOfDiscipline(disciplineId);

  AthleteProfile copyWith({
    String? name,
    double? goal,
    Experience? experience,
    int? daysPerWeek,
  }) {
    return AthleteProfile(
      name: name ?? this.name,
      disciplineId: disciplineId,
      baseline: baseline,
      goal: goal ?? this.goal,
      experience: experience ?? this.experience,
      daysPerWeek: daysPerWeek ?? this.daysPerWeek,
      startedAt: startedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'disciplineId': disciplineId,
        'baseline': baseline,
        'goal': goal,
        'experience': experience.name,
        'daysPerWeek': daysPerWeek,
        'startedAt': startedAt.toIso8601String(),
      };

  factory AthleteProfile.fromJson(Map<String, dynamic> j) => AthleteProfile(
        name: (j['name'] as String?) ?? '',
        disciplineId: j['disciplineId'] as String,
        baseline: (j['baseline'] as num).toDouble(),
        goal: (j['goal'] as num).toDouble(),
        experience: Experience.values.firstWhere(
          (e) => e.name == j['experience'],
          orElse: () => Experience.intermediate,
        ),
        daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 4,
        startedAt: DateTime.parse(j['startedAt'] as String),
      );
}

/// One measured performance (a timed run, a measured jump, a shooting test…).
class ResultEntry {
  final DateTime date;
  final double value;
  final String note;

  const ResultEntry({required this.date, required this.value, this.note = ''});

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'value': value,
        if (note.isNotEmpty) 'note': note,
      };

  factory ResultEntry.fromJson(Map<String, dynamic> j) => ResultEntry(
        date: DateTime.parse(j['date'] as String),
        value: (j['value'] as num).toDouble(),
        note: (j['note'] as String?) ?? '',
      );
}

/// One scored aspect of technique from a form analysis.
class FormCheck {
  final String id;
  final String title;

  /// Measured value, in [unit].
  final double value;
  final String unit;

  /// Target range.
  final double lo;
  final double hi;
  final int score;

  /// What was seen, in plain language.
  final String finding;

  /// One-line coaching cue.
  final String cue;

  /// Drill that fixes it.
  final String drill;

  const FormCheck({
    required this.id,
    required this.title,
    required this.value,
    required this.unit,
    required this.lo,
    required this.hi,
    required this.score,
    required this.finding,
    required this.cue,
    required this.drill,
  });

  /// Inside the target range, judged on the whole number the athlete sees.
  bool get inRange {
    final shown = value.roundToDouble();
    return shown >= lo && shown <= hi;
  }

  /// Only a value inside the range is "dialled in": a near miss still comes
  /// with a finding about what to change, and the label has to agree with it.
  String get verdict {
    if (inRange) return 'Dialled in';
    if (score >= 60) return 'Close';
    return 'Needs work';
  }

  /// All form metrics are reported in whole units (degrees, steps/min, %).
  String get valueText => '${value.toStringAsFixed(0)}$unit';

  String get rangeText => '${lo.toStringAsFixed(0)}–${hi.toStringAsFixed(0)}$unit';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'value': value,
        'unit': unit,
        'lo': lo,
        'hi': hi,
        'score': score,
        'finding': finding,
        'cue': cue,
        'drill': drill,
      };

  factory FormCheck.fromJson(Map<String, dynamic> j) => FormCheck(
        id: j['id'] as String,
        title: j['title'] as String,
        value: (j['value'] as num).toDouble(),
        unit: j['unit'] as String,
        lo: (j['lo'] as num).toDouble(),
        hi: (j['hi'] as num).toDouble(),
        score: (j['score'] as num).toInt(),
        finding: j['finding'] as String,
        cue: j['cue'] as String,
        drill: j['drill'] as String,
      );
}

class FormReport {
  final DateTime date;
  final String disciplineId;
  final int score;

  /// 0–1: how much of the clip had a clearly visible body.
  final double confidence;
  final double seconds;
  final int frames;
  final List<FormCheck> checks;

  const FormReport({
    required this.date,
    required this.disciplineId,
    required this.score,
    required this.confidence,
    required this.seconds,
    required this.frames,
    required this.checks,
  });

  /// Weakest check that still has room to improve, if any.
  FormCheck? get priority {
    FormCheck? worst;
    for (final c in checks) {
      if (c.score >= 85) continue;
      if (worst == null || c.score < worst.score) worst = c;
    }
    return worst;
  }

  FormCheck? get strongest {
    FormCheck? best;
    for (final c in checks) {
      if (best == null || c.score > best.score) best = c;
    }
    return best;
  }

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'disciplineId': disciplineId,
        'score': score,
        'confidence': confidence,
        'seconds': seconds,
        'frames': frames,
        'checks': checks.map((c) => c.toJson()).toList(),
      };

  factory FormReport.fromJson(Map<String, dynamic> j) => FormReport(
        date: DateTime.parse(j['date'] as String),
        disciplineId: j['disciplineId'] as String,
        score: (j['score'] as num).toInt(),
        confidence: (j['confidence'] as num).toDouble(),
        seconds: (j['seconds'] as num).toDouble(),
        frames: (j['frames'] as num).toInt(),
        checks: (j['checks'] as List)
            .map((c) => FormCheck.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
      );
}

class ChatMessage {
  /// 'user' or 'assistant'.
  final String role;
  final String text;

  const ChatMessage(this.role, this.text);

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {'role': role, 'text': text};

  factory ChatMessage.fromJson(Map<String, dynamic> j) =>
      ChatMessage(j['role'] as String, j['text'] as String);
}

/// yyyy-mm-dd key for a calendar day.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday of the week containing [d].
DateTime weekStart(DateTime d) =>
    dateOnly(d).subtract(Duration(days: d.weekday - 1));
