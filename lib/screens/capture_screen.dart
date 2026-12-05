import 'dart:async';
import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../data/store.dart';
import '../logic/form_analysis.dart';
import '../logic/pose_math.dart';
import '../models/sport.dart';
import '../theme.dart';
import '../widgets/pose_painter.dart';
import 'report_screen.dart';

/// Opens the camera form check for the athlete's event.
void openFormCheck(BuildContext context) {
  if (store.discipline.movement == Movement.none) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Camera form analysis isn\'t available for swimming.')),
    );
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => const CaptureScreen()));
}

const Map<Joint, PoseLandmarkType> _landmarkFor = {
  Joint.nose: PoseLandmarkType.nose,
  Joint.leftEar: PoseLandmarkType.leftEar,
  Joint.rightEar: PoseLandmarkType.rightEar,
  Joint.leftShoulder: PoseLandmarkType.leftShoulder,
  Joint.rightShoulder: PoseLandmarkType.rightShoulder,
  Joint.leftElbow: PoseLandmarkType.leftElbow,
  Joint.rightElbow: PoseLandmarkType.rightElbow,
  Joint.leftWrist: PoseLandmarkType.leftWrist,
  Joint.rightWrist: PoseLandmarkType.rightWrist,
  Joint.leftHip: PoseLandmarkType.leftHip,
  Joint.rightHip: PoseLandmarkType.rightHip,
  Joint.leftKnee: PoseLandmarkType.leftKnee,
  Joint.rightKnee: PoseLandmarkType.rightKnee,
  Joint.leftAnkle: PoseLandmarkType.leftAnkle,
  Joint.rightAnkle: PoseLandmarkType.rightAnkle,
  Joint.leftHeel: PoseLandmarkType.leftHeel,
  Joint.rightHeel: PoseLandmarkType.rightHeel,
  Joint.leftToe: PoseLandmarkType.leftFootIndex,
  Joint.rightToe: PoseLandmarkType.rightFootIndex,
};

/// Converts an ML Kit pose (upright-image pixels) into the app's own frame.
PoseFrame poseToFrame(Pose pose, int tMs) {
  final joints = <Joint, Pt>{};
  for (final entry in _landmarkFor.entries) {
    final lm = pose.landmarks[entry.value];
    if (lm != null) joints[entry.key] = Pt(lm.x, lm.y, lm.likelihood);
  }
  return PoseFrame(tMs, joints);
}

const _wholeBody = [
  Joint.leftShoulder,
  Joint.rightShoulder,
  Joint.leftHip,
  Joint.rightHip,
  Joint.leftKnee,
  Joint.rightKnee,
  Joint.leftAnkle,
  Joint.rightAnkle,
];

const Map<DeviceOrientation, int> _deviceDegrees = {
  DeviceOrientation.portraitUp: 0,
  DeviceOrientation.landscapeLeft: 90,
  DeviceOrientation.portraitDown: 180,
  DeviceOrientation.landscapeRight: 270,
};

const _screenChannel = MethodChannel('sportiva/screen');

Future<void> _keepScreenOn(bool on) async {
  try {
    await _screenChannel.invokeMethod<void>('keepOn', on);
  } catch (_) {
    // Not available on this platform; the recording still works.
  }
}

enum _Stage { starting, ready, countdown, recording, analyzing, unavailable }

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with WidgetsBindingObserver {
  static const _recordSeconds = 10;
  static const _delays = [3, 10, 20];

  final PoseDetector _detector = PoseDetector(
    options: PoseDetectorOptions(model: PoseDetectionModel.base, mode: PoseDetectionMode.stream),
  );

  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  CameraController? _controller;

  _Stage _stage = _Stage.starting;
  String? _problem; // why the camera can't be used
  String? _failure; // why the last clip couldn't be scored
  bool _closedByLifecycle = false;

  bool _busy = false;
  PoseFrame? _live;
  Size _imageSize = Size.zero;
  bool _bodyInFrame = false;
  int _framesSeen = 0;

  final List<PoseFrame> _frames = [];
  final Stopwatch _clock = Stopwatch();
  Timer? _ticker;
  int _delay = 10;
  DateTime? _countdownEnds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Landscape fits more running strides in frame.
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _keepScreenOn(true);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _controller?.dispose();
    _detector.close();
    _keepScreenOn(false);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null) return;
      // Release the camera for other apps while we're in the background.
      _ticker?.cancel();
      _clock.stop();
      _controller = null;
      _closedByLifecycle = true;
      controller.dispose();
      if (mounted) setState(() => _stage = _Stage.starting);
    } else if (state == AppLifecycleState.resumed && _closedByLifecycle) {
      _closedByLifecycle = false;
      _openCamera();
    }
  }

  // ------------------------------------------------------------ camera

  Future<void> _startCamera() async {
    try {
      _cameras = await availableCameras();
    } on CameraException catch (e) {
      _showProblem(_describe(e));
      return;
    }
    if (_cameras.isEmpty) {
      _showProblem('No camera was found on this device.');
      return;
    }
    final back = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
    _cameraIndex = back < 0 ? 0 : back;
    await _openCamera();
  }

  Future<void> _openCamera() async {
    if (_cameras.isEmpty) return;
    if (mounted) {
      setState(() {
        _stage = _Stage.starting;
        _problem = null;
        _live = null;
        _bodyInFrame = false;
      });
    }
    final previous = _controller;
    _controller = null;
    await previous?.dispose();

    final controller = CameraController(
      _cameras[_cameraIndex],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _framesSeen = 0;
      await controller.startImageStream(_onImage);
    } on CameraException catch (e) {
      await controller.dispose();
      _showProblem(_describe(e));
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _controller = controller;
      _stage = _Stage.ready;
    });
  }

  String _describe(CameraException e) {
    final code = e.code.toLowerCase();
    if (code.contains('denied') || code.contains('restricted') || code.contains('permission')) {
      return 'Sportiva needs the camera to analyse your form. Allow camera access for Sportiva in your phone\'s Settings, then try again.';
    }
    return 'The camera couldn\'t be started${e.description == null ? '.' : ': ${e.description}'}';
  }

  void _showProblem(String message) {
    if (!mounted) return;
    setState(() {
      _problem = message;
      _stage = _Stage.unavailable;
    });
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _stage != _Stage.ready) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _openCamera();
  }

  // ------------------------------------------------------------ pose stream

  InputImage? _toInputImage(CameraImage image, CameraController controller) {
    final camera = controller.description;
    final InputImageRotation? rotation;
    if (Platform.isAndroid) {
      final device = _deviceDegrees[controller.value.deviceOrientation];
      if (device == null) return null;
      final degrees = camera.lensDirection == CameraLensDirection.front
          ? (camera.sensorOrientation + device) % 360
          : (camera.sensorOrientation - device + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(degrees);
    } else {
      rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    }
    if (rotation == null) return null;

    final raw = image.format.raw;
    final format = raw is int ? InputImageFormatValue.fromRawValue(raw) : null;
    final expected = Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888;
    if (format != expected || image.planes.length != 1) return null;

    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _onImage(CameraImage image) async {
    // The detector takes longer than a frame; drop frames rather than queue.
    if (_busy || !mounted) return;
    final controller = _controller;
    if (controller == null) return;
    final tMs = _clock.elapsedMilliseconds;
    final input = _toInputImage(image, controller);
    if (input == null) return;

    _busy = true;
    try {
      final poses = await _detector.processImage(input);
      if (!mounted) return;
      final rotation = input.metadata!.rotation;
      final sideways =
          rotation == InputImageRotation.rotation90deg || rotation == InputImageRotation.rotation270deg;
      final w = image.width.toDouble();
      final h = image.height.toDouble();
      final frame = poses.isEmpty ? null : poseToFrame(poses.first, tMs);
      if (frame != null && _stage == _Stage.recording) _frames.add(frame);
      setState(() {
        _framesSeen++;
        _live = frame;
        _imageSize = sideways ? Size(h, w) : Size(w, h);
        _bodyInFrame = frame != null && frame.has(_wholeBody);
      });
    } catch (e) {
      debugPrint('Sportiva: pose detection failed: $e');
    } finally {
      _busy = false;
    }
  }

  // ------------------------------------------------------------ recording

  void _onRecordPressed() {
    switch (_stage) {
      case _Stage.ready:
        _beginCountdown();
      case _Stage.countdown:
        _ticker?.cancel();
        setState(() => _stage = _Stage.ready);
      case _Stage.recording:
        _finish();
      case _Stage.starting || _Stage.analyzing || _Stage.unavailable:
        break;
    }
  }

  void _beginCountdown() {
    _ticker?.cancel();
    setState(() {
      _failure = null;
      _stage = _Stage.countdown;
      _countdownEnds = DateTime.now().add(Duration(seconds: _delay));
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      if (DateTime.now().isBefore(_countdownEnds!)) {
        setState(() {});
      } else {
        _beginRecording();
      }
    });
  }

  void _beginRecording() {
    _ticker?.cancel();
    _frames.clear();
    _clock
      ..reset()
      ..start();
    HapticFeedback.heavyImpact();
    setState(() => _stage = _Stage.recording);
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      if (_clock.elapsedMilliseconds >= _recordSeconds * 1000) {
        _finish();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _finish() async {
    if (_stage != _Stage.recording) return;
    _ticker?.cancel();
    _clock.stop();
    HapticFeedback.mediumImpact();
    setState(() => _stage = _Stage.analyzing);

    final clip = List<PoseFrame>.of(_frames);
    try {
      final report = analyzeForm(clip, store.discipline);
      await store.addReport(report);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ReportScreen(report: report, fresh: true)),
      );
    } on AnalysisFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _failure = e.message;
        _stage = _Stage.ready;
      });
    }
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final recording = _stage == _Stage.recording;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (controller != null && controller.value.isInitialized) _preview(controller),
          if (recording)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(border: Border.all(color: coral, width: 6)),
              ),
            ),
          SafeArea(
            child: Stack(
              children: [
                Positioned(top: 8, left: 8, right: 8, child: _topBar()),
                if (_stage == _Stage.countdown) Center(child: _countdownNumber()),
                if (_stage == _Stage.starting)
                  const Center(child: CircularProgressIndicator(color: Colors.white)),
                if (_stage == _Stage.analyzing) Center(child: _analyzing()),
                if (_stage == _Stage.unavailable) Center(child: _unavailable()),
                if (_stage != _Stage.unavailable && _stage != _Stage.analyzing)
                  Align(alignment: Alignment.bottomCenter, child: _controls()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(CameraController controller) {
    final size = controller.value.previewSize;
    if (size == null) return const SizedBox.shrink();
    final front = controller.description.lensDirection == CameraLensDirection.front;
    return LayoutBuilder(builder: (context, box) {
      // previewSize is reported in the sensor's (landscape) orientation.
      final landscape = box.maxWidth > box.maxHeight;
      final long = size.width > size.height ? size.width : size.height;
      final short = size.width > size.height ? size.height : size.width;
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: landscape ? long : short,
            height: landscape ? short : long,
            // The skeleton is a child of the preview so the two scale and
            // crop together.
            child: CameraPreview(
              controller,
              child: CustomPaint(
                painter: PosePainter(frame: _live, imageSize: _imageSize, mirror: front),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _topBar() {
    final recording = _stage == _Stage.recording;
    final Widget status;
    if (recording) {
      final left = (_recordSeconds - _clock.elapsedMilliseconds / 1000).clamp(0, _recordSeconds).ceil();
      status = _chip(Icons.fiber_manual_record, 'Recording · ${left}s left', coral);
    } else if (_stage == _Stage.ready || _stage == _Stage.countdown) {
      if (_framesSeen == 0) {
        status = _chip(Icons.hourglass_empty, 'Starting pose tracking…', Colors.white);
      } else if (_bodyInFrame) {
        status = _chip(Icons.check_circle, 'Whole body in frame', green);
      } else {
        status = _chip(Icons.accessibility_new, 'Step back until your whole body is in frame', amber);
      }
    } else {
      status = const SizedBox.shrink();
    }

    return Row(
      children: [
        _roundButton(Icons.close, 'Close', () => Navigator.maybePop(context)),
        const SizedBox(width: 8),
        Expanded(child: Center(child: status)),
        const SizedBox(width: 8),
        if (_cameras.length > 1 && _stage == _Stage.ready)
          _roundButton(Icons.cameraswitch_outlined, 'Switch camera', _switchCamera)
        else
          const SizedBox(width: 44),
      ],
    );
  }

  Widget _chip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Material(
      color: Colors.black.withValues(alpha: .6),
      shape: const CircleBorder(),
      child: IconButton(tooltip: tooltip, onPressed: onTap, icon: Icon(icon, color: Colors.white)),
    );
  }

  Widget _countdownNumber() {
    final ms = _countdownEnds!.difference(DateTime.now()).inMilliseconds;
    final seconds = (ms / 1000).ceil().clamp(1, _delay);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$seconds',
          style: const TextStyle(
            fontSize: 150,
            fontWeight: FontWeight.w900,
            height: 1,
            shadows: [Shadow(blurRadius: 24, color: Colors.black)],
          ),
        ),
        const Text(
          'Get in position',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            shadows: [Shadow(blurRadius: 12, color: Colors.black)],
          ),
        ),
      ],
    );
  }

  Widget _analyzing() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 16),
          Text('Analysing your form…', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _unavailable() {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const IconBadge(Icons.no_photography_outlined, color: amber, size: 64),
          const SizedBox(height: 18),
          Text(
            _problem ?? 'The camera isn\'t available.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: 22),
          SizedBox(width: 200, child: PrimaryButton(label: 'Try again', onPressed: _startCamera)),
        ],
      ),
    );
  }

  Widget _controls() {
    final guide = captureGuide(store.discipline.movement);
    final recording = _stage == _Stage.recording;
    final counting = _stage == _Stage.countdown;
    final enabled = _stage == _Stage.ready || counting || recording;

    final String hint;
    if (recording) {
      hint = 'Go! Tap the button to stop early.';
    } else if (counting) {
      hint = 'Tap the button to cancel.';
    } else {
      hint = guide.headline;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: .78)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_failure != null && _stage == _Stage.ready) ...[
            _failurePanel(),
            const SizedBox(height: 14),
          ] else ...[
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                shadows: [Shadow(blurRadius: 8, color: Colors.black)],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _stage == _Stage.ready ? _delayButton() : const SizedBox.shrink(),
                ),
              ),
              _recordButton(enabled: enabled, recording: recording, counting: counting),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _stage == _Stage.ready
                      ? Text(
                          'Records ${_recordSeconds}s',
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _delayButton() {
    return Material(
      color: Colors.black.withValues(alpha: .6),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => setState(() {
          _delay = _delays[(_delays.indexOf(_delay) + 1) % _delays.length];
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text('${_delay}s delay', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recordButton({required bool enabled, required bool recording, required bool counting}) {
    final progress = recording ? (_clock.elapsedMilliseconds / (_recordSeconds * 1000)).clamp(0.0, 1.0) : 0.0;
    return Semantics(
      button: true,
      label: recording ? 'Stop recording' : (counting ? 'Cancel countdown' : 'Start form check'),
      child: GestureDetector(
        onTap: enabled ? _onRecordPressed : null,
        child: SizedBox(
          width: 78,
          height: 78,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: CircularProgressIndicator(
                  value: recording ? progress : 1,
                  strokeWidth: 5,
                  color: recording ? coral : Colors.white.withValues(alpha: enabled ? 1 : .35),
                  backgroundColor: Colors.white.withValues(alpha: .25),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: recording || counting ? 30 : 58,
                height: recording || counting ? 30 : 58,
                decoration: BoxDecoration(
                  color: enabled ? coral : coral.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(recording || counting ? 8 : 40),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _failurePanel() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor.withValues(alpha: .96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: amber.withValues(alpha: .5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: amber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'That clip couldn\'t be scored',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(_failure!, style: TextStyle(color: muted, fontSize: 13, height: 1.4)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _failure = null),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
