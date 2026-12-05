import 'dart:math' as math;

/// The body landmarks the analysis uses (a subset of the 33 the pose model
/// returns).
enum Joint {
  nose,
  leftEar,
  rightEar,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
  leftHeel,
  rightHeel,
  leftToe,
  rightToe,
}

/// A landmark in image coordinates: x grows right, y grows DOWN.
class Pt {
  final double x;
  final double y;

  /// How confident the model is that the landmark is in frame (0–1).
  final double c;

  const Pt(this.x, this.y, [this.c = 1]);

  Pt operator -(Pt o) => Pt(x - o.x, y - o.y, math.min(c, o.c));

  double get length => math.sqrt(x * x + y * y);
}

/// One camera frame's pose.
class PoseFrame {
  /// Milliseconds since the recording started.
  final int tMs;
  final List<Pt?> _pts;

  PoseFrame(this.tMs, Map<Joint, Pt> joints)
      : _pts = List<Pt?>.generate(Joint.values.length, (i) => joints[Joint.values[i]]);

  PoseFrame._(this.tMs, this._pts);

  /// The same pose, [ms] later in the clip.
  PoseFrame delayed(int ms) => PoseFrame._(tMs + ms, _pts);

  Pt? operator [](Joint j) => _pts[j.index];

  /// True when every joint in [joints] was seen with at least [minC] confidence.
  bool has(Iterable<Joint> joints, [double minC = .5]) {
    for (final j in joints) {
      final p = _pts[j.index];
      if (p == null || p.c < minC) return false;
    }
    return true;
  }
}

Pt mid(Pt a, Pt b) => Pt((a.x + b.x) / 2, (a.y + b.y) / 2, math.min(a.c, b.c));

double dist(Pt a, Pt b) => (a - b).length;

double deg(double radians) => radians * 180 / math.pi;

/// Interior angle at [b] between segments b→a and b→c, in degrees (0–180).
double angleAt(Pt a, Pt b, Pt c) {
  final v1 = a - b;
  final v2 = c - b;
  final l1 = v1.length;
  final l2 = v2.length;
  if (l1 == 0 || l2 == 0) return double.nan;
  final cos = ((v1.x * v2.x + v1.y * v2.y) / (l1 * l2)).clamp(-1.0, 1.0);
  return deg(math.acos(cos));
}

/// Linear-interpolated percentile ([p] in 0–1) ignoring NaNs.
double percentile(Iterable<double> values, double p) {
  final v = values.where((x) => !x.isNaN).toList()..sort();
  if (v.isEmpty) return double.nan;
  if (v.length == 1) return v.first;
  final pos = p.clamp(0.0, 1.0) * (v.length - 1);
  final lo = pos.floor();
  final hi = pos.ceil();
  return v[lo] + (v[hi] - v[lo]) * (pos - lo);
}

double median(Iterable<double> values) => percentile(values, .5);

/// 3-point median filter: removes single-frame landmark glitches.
List<double> median3(List<double> v) {
  if (v.length < 3) return v;
  final out = List<double>.from(v);
  for (var i = 1; i < v.length - 1; i++) {
    final w = [v[i - 1], v[i], v[i + 1]];
    if (w.any((x) => x.isNaN)) continue;
    w.sort();
    out[i] = w[1];
  }
  return out;
}

/// Residuals of [y] after removing its straight-line trend over [x].
List<double> detrend(List<double> x, List<double> y) {
  final n = x.length;
  if (n < 2) return List<double>.filled(n, 0);
  final mx = x.reduce((a, b) => a + b) / n;
  final my = y.reduce((a, b) => a + b) / n;
  var sxx = 0.0, sxy = 0.0;
  for (var i = 0; i < n; i++) {
    sxx += (x[i] - mx) * (x[i] - mx);
    sxy += (x[i] - mx) * (y[i] - my);
  }
  final slope = sxx == 0 ? 0.0 : sxy / sxx;
  return [for (var i = 0; i < n; i++) y[i] - (my + slope * (x[i] - mx))];
}
