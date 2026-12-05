import 'dart:math' as math;

import '../models/athlete.dart';
import '../models/sport.dart';
import 'pose_math.dart';

/// Thrown when a clip can't be analysed; [message] is shown to the athlete.
class AnalysisFailure implements Exception {
  final String message;
  const AnalysisFailure(this.message);

  @override
  String toString() => message;
}

/// How to film each movement.
class CaptureGuide {
  final String headline;
  final List<String> steps;
  const CaptureGuide(this.headline, this.steps);
}

CaptureGuide captureGuide(Movement m) => switch (m) {
      Movement.sprint => const CaptureGuide('Film your sprint from the side', [
          'Prop the phone side-on at hip height, 6–8 m from your lane. Landscape fits more strides.',
          'Keep your whole body in frame, head to feet.',
          'Sprint past at 90%+ effort. Three or more strides in frame is enough.',
        ]),
      Movement.distanceRun => const CaptureGuide('Film your running from the side', [
          'Prop the phone side-on at hip height, 6–8 m away. A treadmill works well.',
          'Keep your whole body in frame, head to feet.',
          'Run at your race pace for 5–10 seconds.',
        ]),
      Movement.shot => const CaptureGuide('Film your shot from the side', [
          'Prop the phone on your shooting-hand side, 3–4 m away, portrait.',
          'Keep your whole body in frame, including the ball at release.',
          'Start recording, then take one shot at game rhythm.',
        ]),
      Movement.bowling => const CaptureGuide('Film your action from the side', [
          'Prop the phone side-on to the crease, 6–8 m away, facing your chest at delivery.',
          'Keep your whole body in frame through the delivery stride.',
          'Start recording, then bowl one ball at full pace.',
        ]),
      Movement.serve => const CaptureGuide('Film your serve from the side', [
          'Prop the phone on your hitting-arm side, 4–5 m away, portrait.',
          'Keep your whole body and the racket at full reach in frame.',
          'Start recording, then hit one first serve.',
        ]),
      Movement.none => const CaptureGuide('Form analysis not available', []),
    };

// ---------------------------------------------------------------------------
// Scoring
// ---------------------------------------------------------------------------

class _Advice {
  /// `{v}` is replaced with the measured value.
  final String finding;
  final String cue;
  final String drill;
  const _Advice(this.finding, this.cue, this.drill);
}

class _Spec {
  final String id;
  final String title;
  final String unit;

  /// Target range.
  final double lo;
  final double hi;

  /// How far outside the range takes the score to zero.
  final double tol;
  final double weight;
  final _Advice good;
  final _Advice? low;
  final _Advice? high;

  const _Spec({
    required this.id,
    required this.title,
    required this.unit,
    required this.lo,
    required this.hi,
    required this.tol,
    required this.good,
    this.low,
    this.high,
    this.weight = 1,
  });
}

FormCheck? _score(_Spec s, double value) {
  if (value.isNaN || value.isInfinite) return null;
  // Judge the whole number the athlete is shown. A measured 64.6° reads as
  // "65°", and against a 65–95° target that has to score, read and be
  // labelled as on target, not as a near miss.
  final seen = value.roundToDouble();
  final outside = seen < s.lo ? s.lo - seen : (seen > s.hi ? seen - s.hi : 0.0);
  final score = (100 * (1 - outside / s.tol)).clamp(0, 100).round();
  final advice = outside == 0
      ? s.good
      : (seen < s.lo ? (s.low ?? s.good) : (s.high ?? s.good));
  final shown = '${value.toStringAsFixed(0)}${s.unit}';
  return FormCheck(
    id: s.id,
    title: s.title,
    value: value,
    unit: s.unit,
    lo: s.lo,
    hi: s.hi,
    score: score,
    finding: advice.finding.replaceAll('{v}', shown),
    cue: advice.cue,
    drill: advice.drill,
  );
}

class _Measured {
  final Map<String, double> metrics;
  final int frames;
  final double seconds;
  final double confidence;
  const _Measured(this.metrics, this.frames, this.seconds, this.confidence);
}

/// The names of the checks a form analysis reports for [m].
List<String> checkTitles(Movement m) {
  final specs = switch (m) {
    Movement.sprint => _sprintSpecs,
    Movement.distanceRun => _distanceSpecs,
    Movement.shot => _shotSpecs,
    Movement.bowling => _bowlingSpecs,
    Movement.serve => _serveSpecs,
    Movement.none => const <_Spec>[],
  };
  return [for (final s in specs) s.title];
}

/// Scores a recorded clip for [discipline]. Throws [AnalysisFailure] when
/// the clip doesn't contain enough clean footage of the movement.
FormReport analyzeForm(List<PoseFrame> frames, Discipline discipline, {DateTime? now}) {
  final _Measured m;
  final List<_Spec> specs;
  switch (discipline.movement) {
    case Movement.sprint:
      m = _measureRunning(frames);
      specs = _sprintSpecs;
    case Movement.distanceRun:
      m = _measureRunning(frames);
      specs = _distanceSpecs;
    case Movement.shot:
      m = _measureAction(frames, Movement.shot);
      specs = _shotSpecs;
    case Movement.bowling:
      m = _measureAction(frames, Movement.bowling);
      specs = _bowlingSpecs;
    case Movement.serve:
      m = _measureAction(frames, Movement.serve);
      specs = _serveSpecs;
    case Movement.none:
      throw const AnalysisFailure('Form analysis isn\'t available for this event.');
  }

  final checks = <FormCheck>[];
  var total = 0.0;
  var weight = 0.0;
  for (final s in specs) {
    final c = _score(s, m.metrics[s.id] ?? double.nan);
    if (c == null) continue;
    checks.add(c);
    total += c.score * s.weight;
    weight += s.weight;
  }
  if (checks.length < 2) {
    throw const AnalysisFailure(
      'Sportiva couldn\'t measure enough of the movement. Make sure your whole body stays in frame and the light is good, then try again.',
    );
  }

  return FormReport(
    date: now ?? DateTime.now(),
    disciplineId: discipline.id,
    score: (total / weight).round(),
    confidence: m.confidence,
    seconds: m.seconds,
    frames: m.frames,
    checks: checks,
  );
}

// ---------------------------------------------------------------------------
// Running (sprint + distance)
// ---------------------------------------------------------------------------

const _legsAndTrunk = [
  Joint.leftShoulder,
  Joint.rightShoulder,
  Joint.leftHip,
  Joint.rightHip,
  Joint.leftKnee,
  Joint.rightKnee,
  Joint.leftAnkle,
  Joint.rightAnkle,
];

const _notSeen = AnalysisFailure(
  'Sportiva couldn\'t see your whole body for long enough. Move the phone back so you\'re in frame from head to feet, and film side-on in good light.',
);

/// Which way the athlete faces in the image: +1 = toward +x (right).
double _facing(List<PoseFrame> frames) {
  var sum = 0.0;
  for (final f in frames) {
    final torso = dist(
      mid(f[Joint.leftShoulder]!, f[Joint.rightShoulder]!),
      mid(f[Joint.leftHip]!, f[Joint.rightHip]!),
    );
    if (torso <= 0) continue;
    final nose = f[Joint.nose];
    final le = f[Joint.leftEar];
    final re = f[Joint.rightEar];
    if (nose != null && le != null && re != null && nose.c >= .5) {
      sum += (nose.x - mid(le, re).x) / torso;
    }
    for (final (toe, heel) in const [
      (Joint.leftToe, Joint.leftHeel),
      (Joint.rightToe, Joint.rightHeel),
    ]) {
      final t = f[toe];
      final h = f[heel];
      if (t != null && h != null && t.c >= .5 && h.c >= .5) {
        sum += (t.x - h.x) / torso;
      }
    }
  }
  if (sum.abs() < 1e-6) {
    // No face or feet to go on: fall back to direction of travel.
    final first = mid(frames.first[Joint.leftHip]!, frames.first[Joint.rightHip]!);
    final last = mid(frames.last[Joint.leftHip]!, frames.last[Joint.rightHip]!);
    sum = last.x - first.x;
  }
  return sum >= 0 ? 1 : -1;
}

const _tooFewStrides = AnalysisFailure(
  'Sportiva needs at least three running strides in frame. Film side-on, start recording before you run through, and keep your whole body visible.',
);

/// The part of the clip where the athlete is actually running.
///
/// A real clip holds more than the run: standing at the start line, walking
/// back through frame afterwards. Those frames would drag every median toward
/// "upright and slow", so only the most vigorous unbroken stretch is scored.
/// Vigour is how fast the feet scissor past each other, which reads the same
/// whether the athlete crosses the frame or runs on a treadmill.
List<PoseFrame> _runningStretch(List<PoseFrame> frames) {
  final n = frames.length;
  if (n < 3) return frames;

  final t = [for (final f in frames) f.tMs / 1000];
  final sep = <double>[];
  for (final f in frames) {
    final lh = f[Joint.leftHip]!, rh = f[Joint.rightHip]!;
    final lk = f[Joint.leftKnee]!, rk = f[Joint.rightKnee]!;
    final la = f[Joint.leftAnkle]!, ra = f[Joint.rightAnkle]!;
    final legLen = (dist(lh, lk) + dist(lk, la) + dist(rh, rk) + dist(rk, ra)) / 2;
    sep.add(legLen > 0 ? (la.x - ra.x) / legLen : (sep.isEmpty ? 0 : sep.last));
  }

  // A gap this long means the athlete left the frame: a new take starts.
  const gap = .6;
  final take = List<int>.filled(n, 0);
  for (var i = 1; i < n; i++) {
    take[i] = take[i - 1] + (t[i] - t[i - 1] > gap ? 1 : 0);
  }

  // Scissor speed in leg lengths a second, measured across ~0.1 s so that
  // frame-to-frame landmark jitter doesn't pass for movement.
  final speed = List<double>.filled(n, double.nan);
  for (var i = 1; i < n; i++) {
    var j = i - 1;
    while (j > 0 && take[j - 1] == take[i] && t[i] - t[j] < .08) {
      j--;
    }
    if (take[j] != take[i]) continue;
    final dt = t[i] - t[j];
    if (dt > 0) speed[i] = (sep[i] - sep[j]).abs() / dt;
  }

  // Smooth over a stride or so, since the feet pause at each end of a step.
  final vigour = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    var sum = 0.0;
    var count = 0;
    for (var k = i; k >= 0 && take[k] == take[i] && t[i] - t[k] <= .3; k--) {
      if (!speed[k].isNaN) {
        sum += speed[k];
        count++;
      }
    }
    for (var k = i + 1; k < n && take[k] == take[i] && t[k] - t[i] <= .3; k++) {
      if (!speed[k].isNaN) {
        sum += speed[k];
        count++;
      }
    }
    if (count > 0) vigour[i] = sum / count;
  }

  final peak = percentile(vigour, .9);
  // Nobody is moving their legs anywhere in the clip; let the stride check say so.
  if (peak < 1) return frames;

  var bestStart = 0, bestEnd = -1;
  var bestWork = 0.0;
  var i = 0;
  while (i < n) {
    if (vigour[i] < .45 * peak) {
      i++;
      continue;
    }
    var end = i;
    var work = 0.0;
    while (end + 1 < n && take[end + 1] == take[i] && vigour[end + 1] >= .45 * peak) {
      work += vigour[end + 1] * (t[end + 1] - t[end]);
      end++;
    }
    if (work > bestWork) {
      bestWork = work;
      bestStart = i;
      bestEnd = end;
    }
    i = end + 1;
  }
  return bestEnd < 0 ? frames : frames.sublist(bestStart, bestEnd + 1);
}

_Measured _measureRunning(List<PoseFrame> all) {
  final visible = all.where((f) => f.has(_legsAndTrunk)).toList();
  if (visible.length < 10) throw _notSeen;
  final frames = _runningStretch(visible);
  // A sprint crosses the frame in about a second, so the bar is low here;
  // the stride count below is what decides whether there's enough to score.
  if (frames.length < 10) throw _tooFewStrides;
  final seconds = (frames.last.tMs - frames.first.tMs) / 1000;
  if (seconds < .6) throw _tooFewStrides;
  final fps = (frames.length - 1) / seconds;
  final dir = _facing(frames);

  final t = <double>[];
  var trunk = <double>[];
  var thighL = <double>[], thighR = <double>[];
  var kneeL = <double>[], kneeR = <double>[];
  final elbow = <double>[];
  final sep = <double>[];
  final offL = <double>[], offR = <double>[];
  final ankleYL = <double>[], ankleYR = <double>[];
  final hipY = <double>[];
  final leg = <double>[];

  for (final f in frames) {
    final ls = f[Joint.leftShoulder]!, rs = f[Joint.rightShoulder]!;
    final lh = f[Joint.leftHip]!, rh = f[Joint.rightHip]!;
    final lk = f[Joint.leftKnee]!, rk = f[Joint.rightKnee]!;
    final la = f[Joint.leftAnkle]!, ra = f[Joint.rightAnkle]!;
    final sh = mid(ls, rs);
    final hip = mid(lh, rh);
    final legLen = (dist(lh, lk) + dist(lk, la) + dist(rh, rk) + dist(rk, ra)) / 2;
    if (legLen <= 0) continue;

    t.add(f.tMs / 1000);
    leg.add(legLen);
    // Forward lean of the trunk from vertical (+ = leaning the way they run).
    trunk.add(deg(math.atan2((sh.x - hip.x) * dir, hip.y - sh.y)));
    // Thigh angle from straight down (+ = knee in front of the hip).
    thighL.add(deg(math.atan2((lk.x - lh.x) * dir, lk.y - lh.y)));
    thighR.add(deg(math.atan2((rk.x - rh.x) * dir, rk.y - rh.y)));
    kneeL.add(angleAt(lh, lk, la));
    kneeR.add(angleAt(rh, rk, ra));
    sep.add((la.x - ra.x) * dir / legLen);
    offL.add((la.x - lh.x) * dir / legLen);
    offR.add((ra.x - rh.x) * dir / legLen);
    ankleYL.add(la.y);
    ankleYR.add(ra.y);
    hipY.add(hip.y);

    final angles = <double>[];
    for (final (s, e, w) in const [
      (Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist),
      (Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist),
    ]) {
      final ep = f[e];
      final wp = f[w];
      if (ep != null && wp != null && ep.c >= .4 && wp.c >= .4) {
        angles.add(angleAt(f[s]!, ep, wp));
      }
    }
    elbow.add(angles.isEmpty ? double.nan : angles.reduce((a, b) => a + b) / angles.length);
  }
  if (t.length < 10) throw _notSeen;

  // At camera-stream frame rates a sprint stride is only a few frames long,
  // so only filter glitches when there are frames to spare.
  if (fps >= 20) {
    trunk = median3(trunk);
    thighL = median3(thighL);
    thighR = median3(thighR);
    kneeL = median3(kneeL);
    kneeR = median3(kneeR);
  }

  // --- Stride rate: each time the feet scissor past each other is one step.
  const threshold = .12;
  final crossings = <double>[];
  var side = 0;
  for (var i = 0; i < sep.length; i++) {
    final now = sep[i] > threshold ? 1 : (sep[i] < -threshold ? -1 : 0);
    if (now == 0 || now == side) continue;
    if (side != 0) crossings.add(t[i]);
    side = now;
  }
  if (crossings.length < 3) throw _tooFewStrides;
  final cadence = (crossings.length - 1) / (crossings.last - crossings.first) * 60;

  // --- Foot strike: where the foot is, relative to the hip, when it lands.
  final ground = percentile([...ankleYL, ...ankleYR], .95);
  final strikes = <double>[];
  for (final (ys, offs) in [(ankleYL, offL), (ankleYR, offR)]) {
    var wasDown = true; // ignore a contact already in progress at frame 0
    for (var i = 0; i < ys.length; i++) {
      final down = ys[i] >= ground - .08 * leg[i];
      if (down && !wasDown && offs[i] > -.1) strikes.add(math.max(0, offs[i]));
      wasDown = down;
    }
  }

  // --- Bounce: vertical travel of the hips once any drift is removed.
  final bounceRange = () {
    final resid = detrend(t, hipY);
    return percentile(resid, .95) - percentile(resid, .05);
  }();

  final metrics = <String, double>{
    'knee_drive': (percentile(thighL, .92) + percentile(thighR, .92)) / 2,
    'heel_recovery': (percentile(kneeL, .08) + percentile(kneeR, .08)) / 2,
    'posture': median(trunk),
    'arms': median(elbow),
    'cadence': cadence,
    'foot_strike': strikes.isEmpty ? double.nan : median(strikes) * 100,
    'bounce': bounceRange / median(leg) * 100,
  };

  // How much of the run was actually seen, and how many strides back it up.
  final duringRun = all
      .where((f) => f.tMs >= frames.first.tMs && f.tMs <= frames.last.tMs)
      .length;
  final strideEvidence = math.min(1.0, crossings.length / 6);
  final confidence = (frames.length / duringRun) * (.5 + .5 * strideEvidence);
  return _Measured(metrics, frames.length, seconds, confidence.clamp(0.0, 1.0));
}

const _sprintSpecs = <_Spec>[
  _Spec(
    id: 'knee_drive',
    title: 'Knee drive',
    unit: '°',
    lo: 65,
    hi: 95,
    tol: 30,
    weight: 1.2,
    good: _Advice(
      'Your thigh reaches about {v} from vertical — a full, powerful knee drive.',
      'Keep punching the knee to hip height.',
      'A-skips 2 × 20m in your warm-up',
    ),
    low: _Advice(
      'Your thigh peaks about {v} from vertical. Strong sprinters bring it close to horizontal (65–95°), which sets up a longer, more forceful stride.',
      'Punch the knee up and forward until your thigh is nearly parallel to the track.',
      'A-skips 3 × 20m, then wall drives 3 × 10 each leg',
    ),
    high: _Advice(
      'Your thigh lifts to about {v} — past horizontal. The extra height costs time without adding force.',
      'Knee to hip height, then attack the ground.',
      'Straight-leg bounds 3 × 20m',
    ),
  ),
  _Spec(
    id: 'heel_recovery',
    title: 'Heel recovery',
    unit: '°',
    lo: 25,
    hi: 70,
    tol: 35,
    good: _Advice(
      'Your knee folds to about {v} as the leg recovers — a short, quick lever.',
      'Keep the heel cycling tight under your hips.',
      'Butt-kick step-overs 2 × 20m in your warm-up',
    ),
    high: _Advice(
      'Your recovery leg stays about {v} open at the knee. A long, open leg swings through slowly.',
      'Snap the heel to your hip pocket and step over the opposite knee.',
      'Butt-kick step-overs 3 × 20m',
    ),
  ),
  _Spec(
    id: 'posture',
    title: 'Posture',
    unit: '°',
    lo: 2,
    hi: 14,
    tol: 14,
    good: _Advice(
      'Your trunk leans about {v} forward — tall and stacked over your hips.',
      'Stay tall all the way through the line.',
      'Wicket runs 2 × 30m',
    ),
    low: _Advice(
      'Your trunk sits at about {v} — upright or leaning back, which pushes your foot strike out in front.',
      'Lean slightly from the ankles, not the waist.',
      'Falling starts 4 × 20m',
    ),
    high: _Advice(
      'Your trunk leans about {v} forward at speed. Bending at the waist blocks your knee lift and brakes each step.',
      'Run tall: hips under shoulders, chest up.',
      'Wicket runs 4 × 30m, staying tall',
    ),
  ),
  _Spec(
    id: 'arms',
    title: 'Arm action',
    unit: '°',
    lo: 70,
    hi: 115,
    tol: 30,
    weight: .8,
    good: _Advice(
      'Your elbows average about {v} — compact and quick.',
      'Hands drive from cheek to hip pocket.',
      'Seated arm sprints 2 × 15s',
    ),
    low: _Advice(
      'Your elbows stay pinned at about {v}. A cramped swing limits how hard your arms can drive your legs.',
      'Let the elbow open slightly as the hand passes your hip.',
      'Standing arm swings 3 × 20s with relaxed shoulders',
    ),
    high: _Advice(
      'Your elbows open to about {v} on average. Long arms swing slowly, and your legs slow down to match.',
      'Hold the elbows near 90° and drive hands from cheek to hip pocket.',
      'Seated arm sprints 3 × 15s',
    ),
  ),
  _Spec(
    id: 'cadence',
    title: 'Stride rate',
    unit: ' steps/min',
    lo: 235,
    hi: 310,
    tol: 60,
    good: _Advice(
      'Your turnover is about {v} — sprint-speed rhythm.',
      'Quick, light contacts.',
      'Fast-leg drill 2 × 20m',
    ),
    low: _Advice(
      'Your turnover is about {v}. At full speed, club sprinters turn over 240+ and elites 270–300.',
      'Quick, light contacts — get the foot back down fast.',
      'Fast-leg drill 3 × 20m, then quick-step ladder 3 × 2',
    ),
    high: _Advice(
      'Your turnover is about {v} — very quick, but steps this fast are usually short.',
      'Push the ground away and finish each stride.',
      'Bounding 3 × 30m',
    ),
  ),
  _Spec(
    id: 'foot_strike',
    title: 'Foot strike',
    unit: '%',
    lo: 0,
    hi: 30,
    tol: 25,
    good: _Advice(
      'Your foot lands about {v} of a leg length ahead of your hips — close under your centre of mass.',
      'Keep striking down and back.',
      'Wicket runs 2 × 30m',
    ),
    high: _Advice(
      'Your foot lands about {v} of a leg length ahead of your hips. Reaching out in front brakes you on every step.',
      'Strike down and back so the foot lands under your hips.',
      'Straight-leg bounds 3 × 20m, then wicket runs 3 × 30m',
    ),
  ),
];

const _distanceSpecs = <_Spec>[
  _Spec(
    id: 'cadence',
    title: 'Cadence',
    unit: ' steps/min',
    lo: 165,
    hi: 190,
    tol: 25,
    weight: 1.2,
    good: _Advice(
      'Your cadence is about {v} — right in the efficient range.',
      'Hold this rhythm when you tire.',
      'Strides 4 × 80m after easy runs',
    ),
    low: _Advice(
      'Your cadence is about {v}. Most efficient distance runners sit at 165–190; slower turnover usually means longer, heavier steps.',
      'Shorter, quicker steps at the same speed.',
      '4 × 1 min running to a 175 bpm metronome',
    ),
    high: _Advice(
      'Your cadence is about {v} — quick for distance pace. If it feels choppy, let the stride open a little.',
      'Relax and let each stride finish behind you.',
      'Strides 4 × 80m, smooth and long',
    ),
  ),
  _Spec(
    id: 'foot_strike',
    title: 'Foot strike',
    unit: '%',
    lo: 0,
    hi: 25,
    tol: 20,
    weight: 1.2,
    good: _Advice(
      'Your foot lands about {v} of a leg length ahead of your hips — under a bent knee, not out in front.',
      'Keep landing under your hips.',
      'Strides 4 × 80m after easy runs',
    ),
    high: _Advice(
      'Your foot lands about {v} of a leg length ahead of your hips — overstriding. That loads the knee and brakes each step.',
      'Land with your foot under a bent knee.',
      'Cadence strides 4 × 80m, 5% quicker than normal',
    ),
  ),
  _Spec(
    id: 'posture',
    title: 'Posture',
    unit: '°',
    lo: 2,
    hi: 12,
    tol: 12,
    good: _Advice(
      'Your trunk leans about {v} forward — tall, with a slight lean.',
      'Stay tall when you get tired.',
      'Plank 2 × 45s',
    ),
    low: _Advice(
      'Your trunk sits at about {v} — upright or leaning back. That pushes your foot strike ahead of you.',
      'Lean very slightly from the ankles.',
      'Hill strides 4 × 20s',
    ),
    high: _Advice(
      'Your trunk leans about {v} forward. Folding at the waist tightens your hips and shortens your stride.',
      'Tall hips, slight lean from the ankles.',
      'Plank 3 × 45s and glute bridges 3 × 12',
    ),
  ),
  _Spec(
    id: 'bounce',
    title: 'Bounce',
    unit: '%',
    lo: 0,
    hi: 12,
    tol: 10,
    good: _Advice(
      'Your hips rise and fall about {v} of a leg length per stride — your effort is going forward.',
      'Eyes level, quiet head.',
      'Strides 4 × 80m after easy runs',
    ),
    high: _Advice(
      'Your hips rise and fall about {v} of a leg length each stride. Energy going up isn\'t taking you forward.',
      'Run forward, not up — imagine a low ceiling.',
      '4 × 1 min at a slightly quicker cadence, eyes level',
    ),
  ),
  _Spec(
    id: 'knee_drive',
    title: 'Knee lift',
    unit: '°',
    lo: 25,
    hi: 65,
    tol: 25,
    weight: .8,
    good: _Advice(
      'Your thigh lifts about {v} from vertical — economical for distance pace.',
      'Save the big knee lift for your kick.',
      'High-knee marching 2 × 20m',
    ),
    low: _Advice(
      'Your thigh lifts only about {v} from vertical — a shuffle. A little more knee lift lengthens the stride for free.',
      'Drive the knee forward off each push.',
      'High-knee marching 3 × 20m',
    ),
    high: _Advice(
      'Your thigh lifts about {v} from vertical — more than you need at distance pace.',
      'Relax the lift; save it for the kick.',
      'Easy strides 4 × 80m',
    ),
  ),
  _Spec(
    id: 'arms',
    title: 'Arm carriage',
    unit: '°',
    lo: 70,
    hi: 105,
    tol: 30,
    weight: .6,
    good: _Advice(
      'Your elbows average about {v} — relaxed and compact.',
      'Loose hands, shoulders low.',
      'Standing arm swings 2 × 20s',
    ),
    low: _Advice(
      'Your elbows stay pinned at about {v}, which tends to lift the shoulders.',
      'Drop the shoulders and let the arms swing from them.',
      'Standing arm swings 3 × 20s with relaxed shoulders',
    ),
    high: _Advice(
      'Your elbows open to about {v}. Long, low arms rock the trunk side to side.',
      'Bend to about 90° and swing hip to chest.',
      'Standing arm swings 3 × 20s',
    ),
  ),
];

// ---------------------------------------------------------------------------
// Overhead actions (basketball shot, cricket bowling, tennis serve)
// ---------------------------------------------------------------------------

class _Arm {
  final Joint shoulder, elbow, wrist;
  const _Arm(this.shoulder, this.elbow, this.wrist);
}

const _leftArm = _Arm(Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist);
const _rightArm = _Arm(Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist);

_Measured _measureAction(List<PoseFrame> all, Movement movement) {
  final frames = all.where((f) => f.has(_legsAndTrunk)).toList();
  if (frames.length < 8) throw _notSeen;
  final seconds = (frames.last.tMs - frames.first.tMs) / 1000;

  double torso(PoseFrame f) => dist(
        mid(f[Joint.leftShoulder]!, f[Joint.rightShoulder]!),
        mid(f[Joint.leftHip]!, f[Joint.rightHip]!),
      );

  // How far the wrist is above the shoulder, in torso lengths.
  double reach(PoseFrame f, _Arm arm) {
    if (!f.has([arm.elbow, arm.wrist])) return double.nan;
    final len = torso(f);
    if (len <= 0) return double.nan;
    return (f[arm.shoulder]!.y - f[arm.wrist]!.y) / len;
  }

  // The acting arm is the one that reaches overhead LAST: in a serve the
  // toss arm goes up first, in bowling the front arm, in a shot the guide
  // hand comes off before the follow-through.
  _Arm? acting;
  var release = -1;
  var bestReach = 0.0;
  for (final arm in const [_leftArm, _rightArm]) {
    var peak = -1;
    var peakReach = .6; // must clear the shoulder by a clear margin
    for (var i = 0; i < frames.length; i++) {
      final r = reach(frames[i], arm);
      if (!r.isNaN && r > peakReach) {
        peakReach = r;
        peak = i;
      }
    }
    if (peak < 0) continue;
    final later = acting == null ||
        frames[peak].tMs - frames[release].tMs > 80 ||
        ((frames[peak].tMs - frames[release].tMs).abs() <= 80 && peakReach > bestReach);
    if (later) {
      acting = arm;
      release = peak;
      bestReach = peakReach;
    }
  }
  if (acting == null) {
    throw const AnalysisFailure(
      'Sportiva didn\'t see your arm go overhead. Keep your whole body and your hand at full reach in frame, and start recording before you begin the movement.',
    );
  }
  if (release < 2) {
    throw const AnalysisFailure(
      'The recording started mid-movement. Press record first, then begin so the wind-up is captured too.',
    );
  }
  final arm = acting;

  double elbowAt(int i) {
    final f = frames[i];
    if (!f.has([arm.elbow, arm.wrist])) return double.nan;
    return angleAt(f[arm.shoulder]!, f[arm.elbow]!, f[arm.wrist]!);
  }

  double kneeL(int i) =>
      angleAt(frames[i][Joint.leftHip]!, frames[i][Joint.leftKnee]!, frames[i][Joint.leftAnkle]!);
  double kneeR(int i) =>
      angleAt(frames[i][Joint.rightHip]!, frames[i][Joint.rightKnee]!, frames[i][Joint.rightAnkle]!);

  // Arm angle from straight up (0° = vertical, 90° = horizontal).
  double armFromVertical(int i) {
    final s = frames[i][arm.shoulder]!;
    final w = frames[i][arm.wrist]!;
    return deg(math.atan2((w.x - s.x).abs(), s.y - w.y));
  }

  double trunkFromVertical(int i) {
    final f = frames[i];
    final sh = mid(f[Joint.leftShoulder]!, f[Joint.rightShoulder]!);
    final hip = mid(f[Joint.leftHip]!, f[Joint.rightHip]!);
    return deg(math.atan2((sh.x - hip.x).abs(), hip.y - sh.y));
  }

  Iterable<int> window(int ms) sync* {
    final tRelease = frames[release].tMs;
    for (var i = 0; i <= release; i++) {
      if (tRelease - frames[i].tMs <= ms) yield i;
    }
  }

  double minOf(Iterable<double> v) {
    final clean = v.where((x) => !x.isNaN);
    return clean.isEmpty ? double.nan : clean.reduce(math.min);
  }

  double maxOf(Iterable<double> v) {
    final clean = v.where((x) => !x.isNaN);
    return clean.isEmpty ? double.nan : clean.reduce(math.max);
  }

  final lastIndex = frames.length - 1;
  final around = [
    for (var i = math.max(0, release - 1); i <= math.min(lastIndex, release + 1); i++) i,
  ];
  final extension = maxOf(around.map(elbowAt));
  final kneeLoad = minOf(window(1500).map((i) => (kneeL(i) + kneeR(i)) / 2));

  final metrics = <String, double>{};
  switch (movement) {
    case Movement.shot:
      // The ball leaves as the elbow straightens, before the wrist peaks.
      var letGo = release;
      for (final i in window(500)) {
        if (elbowAt(i) >= 150) {
          letGo = i;
          break;
        }
      }
      metrics['set_elbow'] = minOf(window(800).map(elbowAt));
      metrics['release_ext'] = extension;
      metrics['release_angle'] = armFromVertical(letGo);
      metrics['knee_load'] = kneeLoad;
      metrics['balance'] = trunkFromVertical(release);
    case Movement.bowling:
      metrics['arm_ext'] = extension;
      metrics['arm_angle'] = armFromVertical(release);
      // The braced front leg is the straighter of the two at release.
      metrics['front_knee'] = math.max(kneeL(release), kneeR(release));
      metrics['trunk'] = trunkFromVertical(release);
    case Movement.serve:
      metrics['knee_load'] = kneeLoad;
      metrics['contact_ext'] = extension;
      metrics['contact_angle'] = armFromVertical(release);
      metrics['leg_drive'] = (kneeL(release) + kneeR(release)) / 2;
    default:
      break;
  }

  return _Measured(metrics, frames.length, seconds, (frames.length / all.length).clamp(0.0, 1.0));
}

const _shotSpecs = <_Spec>[
  _Spec(
    id: 'set_elbow',
    title: 'Set point',
    unit: '°',
    lo: 65,
    hi: 100,
    tol: 30,
    good: _Advice(
      'Your shooting elbow loads to about {v} — a clean "L" under the ball.',
      'Same set point every shot.',
      'One-hand form shots × 20 close to the rim',
    ),
    low: _Advice(
      'Your shooting elbow closes to about {v}. Bringing the ball that far back makes the release late and flat.',
      'Stop the ball above your shooting eye, elbow at 90°.',
      'One-hand form shots × 30, pausing at the set point',
    ),
    high: _Advice(
      'Your shooting elbow only bends to about {v} before you push. Without the "L" you\'re slinging the ball, not shooting it.',
      'Bring the ball to a 90° "L" above your shooting eye before you push.',
      'One-hand form shots × 30 close to the rim',
    ),
  ),
  _Spec(
    id: 'release_ext',
    title: 'Follow-through',
    unit: '°',
    lo: 155,
    hi: 180,
    tol: 30,
    weight: 1.2,
    good: _Advice(
      'Your arm extends to about {v} — a full follow-through.',
      'Hold the finish until the ball lands.',
      'Hold-the-finish form shots × 20',
    ),
    low: _Advice(
      'Your arm only extends to about {v}. Short-arming the release costs range and makes distance inconsistent.',
      'Finish tall: full elbow extension, hand in the cookie jar.',
      'Hold-the-finish form shots × 30',
    ),
  ),
  _Spec(
    id: 'release_angle',
    title: 'Release angle',
    unit: '°',
    lo: 15,
    hi: 45,
    tol: 20,
    good: _Advice(
      'Your arm is about {v} from vertical at release — a high release with good arc.',
      'Up, then out.',
      'Arc shots over a raised target × 15',
    ),
    low: _Advice(
      'Your arm is about {v} from vertical at release — almost straight up, which sends the ball short.',
      'Release up and toward the rim, elbow finishing above your eyebrow.',
      'Form shots from 2 m × 30, landing the ball just over the front rim',
    ),
    high: _Advice(
      'Your arm is about {v} from vertical at release — a flat push. Low arc shrinks the target.',
      'Shoot up, then out: elbow finishes above your eyebrow.',
      'Arc shots over a raised target × 20',
    ),
  ),
  _Spec(
    id: 'knee_load',
    title: 'Leg load',
    unit: '°',
    lo: 105,
    hi: 145,
    tol: 25,
    good: _Advice(
      'Your knees bend to about {v} before the shot — your legs are doing the work.',
      'Dip and rise in one motion.',
      'Dip-and-rise shots × 15',
    ),
    low: _Advice(
      'Your knees bend to about {v} — a deep squat that slows your release.',
      'A quicker, shallower dip.',
      'Catch-and-shoot × 20 with a short dip',
    ),
    high: _Advice(
      'Your knees only bend to about {v}. With straight legs, the shot comes from your arms and falls short when you tire.',
      'Sit into the shot — power comes from the floor.',
      'Dip-and-rise shots without a jump × 20',
    ),
  ),
  _Spec(
    id: 'balance',
    title: 'Balance',
    unit: '°',
    lo: 0,
    hi: 10,
    tol: 12,
    weight: .8,
    good: _Advice(
      'Your trunk is about {v} off vertical at release — balanced.',
      'Land where you took off.',
      'Jump-stop shots on a line × 15',
    ),
    high: _Advice(
      'Your trunk tilts about {v} at release. Leaning or fading changes your distance every shot.',
      'Shoulders over hips; land where you took off.',
      'Jump-stop shots on a line × 20',
    ),
  ),
];

const _bowlingSpecs = <_Spec>[
  _Spec(
    id: 'arm_ext',
    title: 'Bowling arm',
    unit: '°',
    lo: 165,
    hi: 180,
    tol: 25,
    weight: 1.2,
    good: _Advice(
      'Your bowling arm is about {v} at release — long and straight.',
      'Brush your ear on the way through.',
      'Standing-start bowls × 12',
    ),
    low: _Advice(
      'Your bowling arm is bent to about {v} at release. A straight arm is a longer lever, and straightening it during delivery is what the 15° rule limits.',
      'Long, straight arm — brush your ear.',
      'Standing-start bowls × 18 with a straight-arm focus',
    ),
  ),
  _Spec(
    id: 'arm_angle',
    title: 'Release height',
    unit: '°',
    lo: 0,
    hi: 25,
    tol: 25,
    good: _Advice(
      'Your arm is about {v} from vertical at release — a high action.',
      'Reach tall at the crease.',
      'Bowl over a raised rope × 12',
    ),
    high: _Advice(
      'Your arm is about {v} from vertical at release — a round-arm action that gives up bounce and pace.',
      'Reach tall at release.',
      'Bowl over a raised rope × 18',
    ),
  ),
  _Spec(
    id: 'front_knee',
    title: 'Front-leg brace',
    unit: '°',
    lo: 160,
    hi: 180,
    tol: 30,
    weight: 1.2,
    good: _Advice(
      'Your front knee is about {v} at release — a firm leg to bowl over.',
      'Land tall and bowl over the top.',
      'One-step bowls over a braced front leg × 12',
    ),
    low: _Advice(
      'Your front knee collapses to about {v} at release. A soft front leg leaks the pace your run-up built.',
      'Land on a firm front leg and bowl over it.',
      'One-step bowls over a braced front leg × 18',
    ),
  ),
  _Spec(
    id: 'trunk',
    title: 'Trunk drive',
    unit: '°',
    lo: 15,
    hi: 45,
    tol: 20,
    good: _Advice(
      'Your trunk is about {v} forward at release — driving over the front leg.',
      'Chest through to the target.',
      'Med-ball slams 2 × 8',
    ),
    low: _Advice(
      'Your trunk is only about {v} forward at release. Staying upright leaves trunk speed out of the ball.',
      'Drive your chest over the front leg through release.',
      'Med-ball slams 3 × 8',
    ),
    high: _Advice(
      'Your trunk is about {v} forward at release — falling away rather than driving through.',
      'Stay tall, head over the front foot.',
      'Follow-through holds × 10',
    ),
  ),
];

const _serveSpecs = <_Spec>[
  _Spec(
    id: 'knee_load',
    title: 'Knee bend',
    unit: '°',
    lo: 100,
    hi: 140,
    tol: 30,
    good: _Advice(
      'Your knees bend to about {v} in the trophy position — loaded and ready.',
      'Bend as the toss goes up.',
      'Trophy-pause serves × 10',
    ),
    low: _Advice(
      'Your knees bend to about {v} — deeper than you can drive out of quickly.',
      'A shorter, springier bend.',
      'Trophy-pause serves × 15',
    ),
    high: _Advice(
      'Your knees only bend to about {v}. Without the load, the serve is all arm.',
      'Bend your knees as the toss goes up, then explode.',
      'Trophy-pause serves × 20',
    ),
  ),
  _Spec(
    id: 'contact_ext',
    title: 'Contact reach',
    unit: '°',
    lo: 160,
    hi: 180,
    tol: 25,
    weight: 1.2,
    good: _Advice(
      'Your hitting arm is about {v} at contact — full stretch.',
      'Reach up to every ball.',
      'Serves from the knees × 10',
    ),
    low: _Advice(
      'Your hitting arm is bent to about {v} at contact. Meeting the ball below full reach costs height, angle and pace.',
      'Hit at full stretch — reach up to the ball.',
      'Serves from the knees × 15, reaching up',
    ),
  ),
  _Spec(
    id: 'contact_angle',
    title: 'Contact point',
    unit: '°',
    lo: 5,
    hi: 30,
    tol: 20,
    good: _Advice(
      'Your arm is about {v} from vertical at contact — up and slightly in front.',
      'Toss to one o\'clock.',
      'Toss-and-catch at full reach × 15',
    ),
    low: _Advice(
      'Your arm is about {v} from vertical at contact — directly overhead, which makes it hard to hit down into the box.',
      'Toss a little further in front.',
      'Toss-and-catch at full reach × 20',
    ),
    high: _Advice(
      'Your arm is about {v} from vertical at contact. The ball has dropped or drifted too far away.',
      'Toss slightly in front and meet the ball at one o\'clock.',
      'Toss-and-catch at full reach × 20',
    ),
  ),
  _Spec(
    id: 'leg_drive',
    title: 'Leg drive',
    unit: '°',
    lo: 155,
    hi: 180,
    tol: 30,
    good: _Advice(
      'Your legs are about {v} at contact — fully driven up into the ball.',
      'Hit on the way up.',
      'Serves landing inside the baseline × 10',
    ),
    low: _Advice(
      'Your knees are still bent to about {v} at contact. The leg drive is finishing after the hit, not into it.',
      'Finish the leg drive before contact — hit on the way up.',
      'Serves landing inside the baseline × 15',
    ),
  ),
];
