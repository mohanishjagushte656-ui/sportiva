import 'package:flutter_test/flutter_test.dart';
import 'package:sportiva/logic/form_analysis.dart';
import 'package:sportiva/logic/pose_math.dart';
import 'package:sportiva/models/athlete.dart';
import 'package:sportiva/models/sport.dart';

import 'synthetic_poses.dart';

FormCheck check(FormReport r, String id) => r.checks.firstWhere((c) => c.id == id);

void main() {
  final sprint = disciplineById('ath_100');
  final fiveK = disciplineById('ath_5000');

  group('pose maths', () {
    test('angleAt measures the interior angle', () {
      expect(angleAt(const Pt(0, 0), const Pt(1, 0), const Pt(1, 1)), closeTo(90, 1e-9));
      expect(angleAt(const Pt(0, 0), const Pt(1, 0), const Pt(2, 0)), closeTo(180, 1e-9));
    });

    test('percentile interpolates and ignores NaN', () {
      expect(percentile([1, 2, 3, 4, double.nan], .5), closeTo(2.5, 1e-9));
      expect(percentile([10], .9), 10);
    });
  });

  group('sprint analysis', () {
    test('recovers the gait a runner was built with', () {
      final report = analyzeForm(
        syntheticRunner(stepsPerMinute: 270, thighFront: 80, lean: 8, elbow: 90),
        sprint,
      );
      expect(check(report, 'cadence').value, closeTo(270, 10));
      expect(check(report, 'knee_drive').value, closeTo(78, 5));
      expect(check(report, 'posture').value, closeTo(8, 1));
      expect(check(report, 'arms').value, closeTo(90, 3));
      expect(check(report, 'heel_recovery').value, closeTo(48, 8));
      expect(report.score, greaterThanOrEqualTo(85));
    });

    test('gives the same answer whichever way the athlete runs', () {
      final right = analyzeForm(syntheticRunner(facing: 1, speedPxPerSec: 150), sprint);
      final left = analyzeForm(syntheticRunner(facing: -1, speedPxPerSec: 150), sprint);
      expect(check(left, 'knee_drive').value, closeTo(check(right, 'knee_drive').value, 1));
      expect(check(left, 'posture').value, closeTo(check(right, 'posture').value, .5));
    });

    test('flags low knees, slow turnover and a waist bend', () {
      final report = analyzeForm(
        syntheticRunner(stepsPerMinute: 180, thighFront: 40, lean: 28, elbow: 150),
        sprint,
      );
      expect(check(report, 'knee_drive').score, lessThan(60));
      expect(check(report, 'cadence').score, lessThan(60));
      expect(check(report, 'posture').score, lessThan(60));
      expect(check(report, 'arms').score, lessThan(60));
      expect(report.priority, isNotNull);
      expect(report.score, lessThan(60));
      // The advice follows the direction of the fault.
      expect(check(report, 'knee_drive').cue, contains('Punch the knee'));
      expect(check(report, 'posture').cue, contains('Run tall'));
    });

    test('still works at the low frame rates a phone stream gives', () {
      final report = analyzeForm(
        syntheticRunner(fps: 14, seconds: 2, stepsPerMinute: 260),
        sprint,
      );
      expect(check(report, 'cadence').value, closeTo(260, 20));
    });

    test('scores the run, not the standing around before or the walk back after', () {
      const run = (stepsPerMinute: 270.0, thighFront: 80.0, lean: 8.0, elbow: 90.0);
      final sprintPass = syntheticRunner(
        seconds: 1.4,
        stepsPerMinute: run.stepsPerMinute,
        thighFront: run.thighFront,
        lean: run.lean,
        elbow: run.elbow,
        speedPxPerSec: 400,
      );
      final clip = [
        // Two seconds waiting on the line, upright, arms hanging.
        ...syntheticRunner(seconds: 2, thighFront: 2, thighBack: -2, kneeMin: 170, kneeMax: 175, lean: 0, elbow: 170),
        // Out of frame for a second, then the sprint.
        for (final f in sprintPass) f.delayed(3000),
        // Out of frame again, then a slow walk back the other way.
        for (final f in syntheticRunner(
          seconds: 3,
          stepsPerMinute: 110,
          thighFront: 25,
          thighBack: -15,
          kneeMin: 140,
          lean: 2,
          elbow: 160,
          facing: -1,
          speedPxPerSec: 90,
        ))
          f.delayed(6000),
      ];

      final mixed = analyzeForm(clip, sprint);
      final clean = analyzeForm(sprintPass, sprint);
      for (final id in ['cadence', 'knee_drive', 'posture', 'arms', 'heel_recovery']) {
        expect(check(mixed, id).value, closeTo(check(clean, id).value, 1e-6), reason: id);
      }
      expect(check(mixed, 'cadence').value, closeTo(270, 15));
      expect(mixed.seconds, closeTo(1.4, .1));
      expect(mixed.score, clean.score);
    });

    test('a steady treadmill run is scored from start to finish', () {
      final report = analyzeForm(
        syntheticRunner(seconds: 6, stepsPerMinute: 172, thighFront: 45, thighBack: -20, kneeMin: 90),
        fiveK,
      );
      expect(report.seconds, closeTo(6, .1));
      expect(report.confidence, greaterThan(.9));
    });

    test('a value that displays as on target is scored and described as on target', () {
      // Find a runner whose knee drive measures just under the 65° lower
      // bound but is shown, rounded, as 65°.
      FormCheck? edge;
      for (var thigh = 66.0; thigh < 70 && edge == null; thigh += .05) {
        final c = check(analyzeForm(syntheticRunner(thighFront: thigh), sprint), 'knee_drive');
        if (c.value >= 64.5 && c.value < 65) edge = c;
      }
      expect(edge, isNotNull, reason: 'no synthetic runner landed in 64.5–65°');
      expect(edge!.valueText, '65°');
      expect(edge.score, 100);
      expect(edge.verdict, 'Dialled in');
      expect(edge.finding, contains('full, powerful knee drive'));
    });

    test('distance profile scores the same stride differently', () {
      final frames = syntheticRunner(stepsPerMinute: 176, thighFront: 45, thighBack: -20, kneeMin: 90);
      final asDistance = analyzeForm(frames, fiveK);
      final asSprint = analyzeForm(frames, sprint);
      expect(check(asDistance, 'cadence').score, 100);
      expect(check(asSprint, 'cadence').score, lessThan(60));
      expect(asDistance.checks.any((c) => c.id == 'bounce'), isTrue);
    });
  });

  group('unusable clips', () {
    test('too few frames', () {
      expect(
        () => analyzeForm(syntheticRunner(seconds: .2), sprint),
        throwsA(isA<AnalysisFailure>()),
      );
    });

    test('body not clearly visible', () {
      expect(
        () => analyzeForm(syntheticRunner(confidence: .2), sprint),
        throwsA(isA<AnalysisFailure>()),
      );
    });

    test('standing still is not running', () {
      final still = syntheticRunner(thighFront: 2, thighBack: -2, kneeMin: 170, kneeMax: 175);
      expect(
        () => analyzeForm(still, sprint),
        throwsA(isA<AnalysisFailure>().having((e) => e.message, 'message', contains('three running strides'))),
      );
    });

    test('swimming has no camera analysis', () {
      expect(
        () => analyzeForm(syntheticRunner(), disciplineById('sw_50')),
        throwsA(isA<AnalysisFailure>()),
      );
    });
  });

  group('overhead actions', () {
    test('basketball shot: reads set point, follow-through and leg load', () {
      final report = analyzeForm(
        syntheticOverheadAction(kneeDip: 120, setElbow: 85, releaseElbow: 175, armFromVertical: 30),
        disciplineById('bb_ft'),
      );
      expect(check(report, 'set_elbow').value, closeTo(85, 6));
      expect(check(report, 'release_ext').value, closeTo(175, 5));
      expect(check(report, 'knee_load').value, closeTo(120, 6));
      expect(check(report, 'balance').value, closeTo(4, 2));
      expect(report.score, greaterThanOrEqualTo(85));
    });

    test('basketball shot: flags stiff legs and a short arm', () {
      final report = analyzeForm(
        syntheticOverheadAction(kneeDip: 165, releaseElbow: 130),
        disciplineById('bb_ft'),
      );
      expect(check(report, 'knee_load').score, lessThan(60));
      expect(check(report, 'release_ext').score, lessThan(60));
    });

    test('tennis serve: the hitting arm is the one that goes up last', () {
      final report = analyzeForm(
        syntheticOverheadAction(otherArmUpFirst: true, armFromVertical: 15, kneeDip: 115),
        disciplineById('tn_speed'),
      );
      // Measured on the hitting arm (straight at contact), not the toss arm.
      expect(check(report, 'contact_ext').value, closeTo(175, 5));
      expect(check(report, 'contact_angle').value, closeTo(15, 8));
      expect(check(report, 'leg_drive').value, closeTo(172, 5));
    });

    test('cricket bowling: flags a bent arm and a collapsing front knee', () {
      final report = analyzeForm(
        syntheticOverheadAction(releaseElbow: 140, kneeAtRelease: 130, armFromVertical: 10, trunkLean: 25),
        disciplineById('cr_bowl'),
      );
      expect(check(report, 'arm_ext').score, lessThan(60));
      expect(check(report, 'front_knee').score, lessThan(60));
      expect(check(report, 'trunk').score, 100);
    });

    test('no overhead movement is reported, not scored', () {
      expect(
        () => analyzeForm(syntheticRunner(), disciplineById('bb_ft')),
        throwsA(isA<AnalysisFailure>()),
      );
    });
  });
}
