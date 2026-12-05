import 'dart:math' as math;

import 'package:sportiva/logic/pose_math.dart';

double _rad(double d) => d * math.pi / 180;

/// A stick-figure runner filmed side-on, built from the joint angles the
/// analysis is supposed to recover.
List<PoseFrame> syntheticRunner({
  double seconds = 3,
  double fps = 30,
  double stepsPerMinute = 270,
  double thighFront = 80,
  double thighBack = -25,
  double kneeMin = 45,
  double kneeMax = 165,
  double lean = 8,
  double elbow = 90,
  double speedPxPerSec = 0,
  int facing = 1,
  double confidence = .95,
}) {
  const thigh = 100.0, shank = 100.0, torso = 130.0, upper = 70.0, fore = 65.0;
  final dir = facing.toDouble();
  final strideHz = stepsPerMinute / 60 / 2;
  final frames = <PoseFrame>[];
  final count = (seconds * fps).round();

  Pt p(double x, double y) => Pt(x, y, confidence);

  for (var i = 0; i < count; i++) {
    final t = i / fps;
    final phase = 2 * math.pi * strideHz * t;
    final hipX = 600 + dir * speedPxPerSec * t;
    final hipY = 500 + 6 * math.sin(2 * phase);
    final hip = p(hipX, hipY);

    final shoulder = p(
      hipX + dir * torso * math.sin(_rad(lean)),
      hipY - torso * math.cos(_rad(lean)),
    );

    (Pt, Pt) legAt(double ph) {
      final mid = (thighFront + thighBack) / 2;
      final amp = (thighFront - thighBack) / 2;
      final thighAngle = mid + amp * math.sin(ph);
      // Knee is most folded while the thigh swings forward.
      final knee = (kneeMax + kneeMin) / 2 - (kneeMax - kneeMin) / 2 * math.cos(ph);
      final kneePt = p(
        hipX + dir * thigh * math.sin(_rad(thighAngle)),
        hipY + thigh * math.cos(_rad(thighAngle)),
      );
      final shankAngle = thighAngle - (180 - knee);
      final anklePt = p(
        kneePt.x + dir * shank * math.sin(_rad(shankAngle)),
        kneePt.y + shank * math.cos(_rad(shankAngle)),
      );
      return (kneePt, anklePt);
    }

    (Pt, Pt) armAt(double ph) {
      final swing = 35 * math.sin(ph);
      final elbowPt = p(
        shoulder.x + dir * upper * math.sin(_rad(swing)),
        shoulder.y + upper * math.cos(_rad(swing)),
      );
      final foreAngle = swing + (180 - elbow);
      final wristPt = p(
        elbowPt.x + dir * fore * math.sin(_rad(foreAngle)),
        elbowPt.y + fore * math.cos(_rad(foreAngle)),
      );
      return (elbowPt, wristPt);
    }

    final (lk, la) = legAt(phase);
    final (rk, ra) = legAt(phase + math.pi);
    final (le, lw) = armAt(phase + math.pi);
    final (re, rw) = armAt(phase);

    frames.add(PoseFrame((t * 1000).round(), {
      Joint.nose: p(shoulder.x + dir * 18, shoulder.y - 45),
      Joint.leftEar: p(shoulder.x, shoulder.y - 45),
      Joint.rightEar: p(shoulder.x, shoulder.y - 45),
      Joint.leftShoulder: shoulder,
      Joint.rightShoulder: shoulder,
      Joint.leftElbow: le,
      Joint.rightElbow: re,
      Joint.leftWrist: lw,
      Joint.rightWrist: rw,
      Joint.leftHip: hip,
      Joint.rightHip: hip,
      Joint.leftKnee: lk,
      Joint.rightKnee: rk,
      Joint.leftAnkle: la,
      Joint.rightAnkle: ra,
      Joint.leftHeel: p(la.x - dir * 8, la.y + 6),
      Joint.rightHeel: p(ra.x - dir * 8, ra.y + 6),
      Joint.leftToe: p(la.x + dir * 22, la.y + 8),
      Joint.rightToe: p(ra.x + dir * 22, ra.y + 8),
    }));
  }
  return frames;
}

/// A stick figure doing one overhead action with the right arm: the knees
/// dip to [kneeDip] and extend, the elbow loads to [setElbow] then
/// straightens to [releaseElbow] as the arm rises to [armFromVertical].
List<PoseFrame> syntheticOverheadAction({
  double fps = 30,
  double kneeDip = 120,
  double kneeAtRelease = 172,
  double setElbow = 85,
  double releaseElbow = 175,
  double armFromVertical = 30,
  double trunkLean = 4,
  bool otherArmUpFirst = false,
}) {
  const thigh = 100.0, shank = 100.0, torso = 130.0, upper = 70.0, fore = 65.0;
  final frames = <PoseFrame>[];
  const total = 1.6; // seconds
  final count = (total * fps).round();

  Pt p(double x, double y) => Pt(x, y, .95);
  double lerp(double a, double b, double u) => a + (b - a) * u.clamp(0.0, 1.0);

  for (var i = 0; i < count; i++) {
    final t = i / fps;
    // 0–0.6s: dip. 0.6–1.2s: rise and release. 1.2s+: hold the finish.
    final dip = t < .6 ? t / .6 : 1 - (t - .6) / .6;
    final rise = (t - .6) / .6;
    final knee = t < .6
        ? lerp(170, kneeDip, dip)
        : lerp(kneeDip, kneeAtRelease, rise);
    final elbow = t < .6 ? lerp(120, setElbow, t / .6) : lerp(setElbow, releaseElbow, rise);
    // Upper arm: from pointing forward-down to its release angle.
    final upperFromUp = t < .6 ? lerp(120, 80, t / .6) : lerp(80, armFromVertical, rise);

    // Legs: symmetric squat, ankles fixed on the ground.
    final half = _rad((180 - knee) / 2);
    final ankle = p(500, 900);
    final kneePt = p(ankle.x + shank * math.sin(half), ankle.y - shank * math.cos(half));
    final hip = p(kneePt.x - thigh * math.sin(half), kneePt.y - thigh * math.cos(half));
    final shoulder = p(
      hip.x + torso * math.sin(_rad(trunkLean)),
      hip.y - torso * math.cos(_rad(trunkLean)),
    );

    final elbowPt = p(
      shoulder.x + upper * math.sin(_rad(upperFromUp)),
      shoulder.y - upper * math.cos(_rad(upperFromUp)),
    );
    // Forearm folds back toward the head by the elbow flexion.
    final foreFromUp = upperFromUp - (180 - elbow);
    final wristPt = p(
      elbowPt.x + fore * math.sin(_rad(foreFromUp)),
      elbowPt.y - fore * math.cos(_rad(foreFromUp)),
    );

    // The other arm either hangs, or reaches overhead early (a ball toss).
    final otherUp = otherArmUpFirst && t > .2 && t < .7;
    final otherElbow = otherUp
        ? p(shoulder.x + 10, shoulder.y - upper)
        : p(shoulder.x + 5, shoulder.y + upper);
    final otherWrist = otherUp
        ? p(shoulder.x + 15, shoulder.y - upper - fore)
        : p(shoulder.x + 10, shoulder.y + upper + fore);

    frames.add(PoseFrame((t * 1000).round(), {
      Joint.nose: p(shoulder.x + 18, shoulder.y - 45),
      Joint.leftEar: p(shoulder.x, shoulder.y - 45),
      Joint.rightEar: p(shoulder.x, shoulder.y - 45),
      Joint.leftShoulder: shoulder,
      Joint.rightShoulder: shoulder,
      Joint.leftElbow: otherElbow,
      Joint.leftWrist: otherWrist,
      Joint.rightElbow: elbowPt,
      Joint.rightWrist: wristPt,
      Joint.leftHip: hip,
      Joint.rightHip: hip,
      Joint.leftKnee: kneePt,
      Joint.rightKnee: kneePt,
      Joint.leftAnkle: ankle,
      Joint.rightAnkle: ankle,
    }));
  }
  return frames;
}
