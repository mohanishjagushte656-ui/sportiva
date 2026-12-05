import 'package:flutter/material.dart';

import '../logic/pose_math.dart';
import '../theme.dart';

const List<(Joint, Joint)> _bones = [
  (Joint.leftShoulder, Joint.rightShoulder),
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftShoulder, Joint.leftHip),
  (Joint.rightShoulder, Joint.rightHip),
  (Joint.leftShoulder, Joint.leftElbow),
  (Joint.leftElbow, Joint.leftWrist),
  (Joint.rightShoulder, Joint.rightElbow),
  (Joint.rightElbow, Joint.rightWrist),
  (Joint.leftHip, Joint.leftKnee),
  (Joint.leftKnee, Joint.leftAnkle),
  (Joint.rightHip, Joint.rightKnee),
  (Joint.rightKnee, Joint.rightAnkle),
  (Joint.leftAnkle, Joint.leftHeel),
  (Joint.leftHeel, Joint.leftToe),
  (Joint.rightAnkle, Joint.rightHeel),
  (Joint.rightHeel, Joint.rightToe),
];

/// Draws the tracked skeleton over the camera preview.
///
/// [frame] is in upright-image pixels ([imageSize]); the painter stretches
/// it to its own box, which must cover exactly the same area as the preview.
class PosePainter extends CustomPainter {
  final PoseFrame? frame;
  final Size imageSize;

  /// Front cameras show a mirrored preview, so x is flipped to match.
  final bool mirror;

  PosePainter({required this.frame, required this.imageSize, this.mirror = false});

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null || imageSize.width <= 0 || imageSize.height <= 0) return;

    Offset? at(Joint j) {
      final p = f[j];
      if (p == null || p.c < .5) return null;
      final nx = p.x / imageSize.width;
      return Offset((mirror ? 1 - nx : nx) * size.width, p.y / imageSize.height * size.height);
    }

    final bone = Paint()
      ..color = lightPurple
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in _bones) {
      final pa = at(a);
      final pb = at(b);
      if (pa != null && pb != null) canvas.drawLine(pa, pb, bone);
    }

    final dot = Paint()..color = Colors.white;
    final ring = Paint()..color = purple;
    for (final j in Joint.values) {
      if (j == Joint.leftEar || j == Joint.rightEar) continue;
      final p = at(j);
      if (p == null) continue;
      canvas.drawCircle(p, 5.5, ring);
      canvas.drawCircle(p, 3, dot);
    }
  }

  @override
  bool shouldRepaint(covariant PosePainter old) =>
      old.frame != frame || old.imageSize != imageSize || old.mirror != mirror;
}
