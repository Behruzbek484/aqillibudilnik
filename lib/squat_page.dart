import 'dart:math';
import 'package:alarm/alarm.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'main.dart';

class SquatPage extends StatefulWidget {
  const SquatPage({super.key, required this.id});

  final int id;

  @override
  State<SquatPage> createState() => _SquatPageState();
}

class _SquatPageState extends State<SquatPage> {
  final detector = PoseDetector(options: PoseDetectorOptions());
  CameraController? camera;
  final exercise = Random().nextInt(3);
  int count = 0;
  bool busy = false;
  bool down = false;
  bool done = false;
  bool failed = false;
  String hint = 'Butun tanangiz ko\'rinsin';

  String get title => ['O\'tirib turing', 'Qo\'llarni ko\'taring', 'Sakrab qo\'l-oyoq oching'][exercise];
  int get goal => [10, 15, 10][exercise];

  @override
  void initState() {
    super.initState();
    startCamera();
  }

  Future<void> startCamera() async {
    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => camera = controller);
      await controller.startImageStream((image) => check(image, front.sensorOrientation));
    } catch (e) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> check(CameraImage image, int degrees) async {
    if (busy || done) return;
    busy = true;
    try {
      final plane = image.planes.first;
      final poses = await detector.processImage(InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(degrees)!,
          format: InputImageFormat.nv21,
          bytesPerRow: plane.bytesPerRow,
        ),
      ));
      if (!mounted || done) return;
      final state = poses.isEmpty ? null : phase(poses.first);
      if (state == null) {
        setState(() => hint = 'Orqaroqqa turing, to\'liq ko\'rining');
      } else if (!down && state == true) {
        setState(() {
          down = true;
          hint = 'Endi qayting';
        });
      } else if (down && state == false) {
        setState(() {
          down = false;
          count++;
          hint = 'Yana bir marta';
        });
        if (count >= goal) finish();
      }
    } catch (e) {
      if (mounted) setState(() => failed = true);
    } finally {
      busy = false;
    }
  }

  bool? phase(Pose pose) {
    PoseLandmark? point(PoseLandmarkType type) {
      final m = pose.landmarks[type];
      return m == null || m.likelihood < 0.5 ? null : m;
    }

    if (exercise == 0) {
      final angle = kneeAngle(pose);
      if (angle == null) return null;
      if (angle < 115) return true;
      if (angle > 155) return false;
      return down;
    }
    final ls = point(PoseLandmarkType.leftShoulder);
    final rs = point(PoseLandmarkType.rightShoulder);
    final lw = point(PoseLandmarkType.leftWrist);
    final rw = point(PoseLandmarkType.rightWrist);
    if (ls == null || rs == null || lw == null || rw == null) return null;
    final handsUp = lw.y < ls.y && rw.y < rs.y;
    final handsDown = lw.y > ls.y && rw.y > rs.y;
    if (exercise == 1) {
      if (handsUp) return true;
      if (handsDown) return false;
      return down;
    }
    final la = point(PoseLandmarkType.leftAnkle);
    final ra = point(PoseLandmarkType.rightAnkle);
    if (la == null || ra == null) return null;
    final spread = (la.x - ra.x).abs() / max((ls.x - rs.x).abs(), 1);
    if (handsUp && spread > 1.4) return true;
    if (handsDown && spread < 1.2) return false;
    return down;
  }

  double? kneeAngle(Pose pose) {
    final sides = [
      [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
      [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
    ];
    final angles = <double>[];
    for (final side in sides) {
      final p = side.map((type) => pose.landmarks[type]).toList();
      if (p.any((m) => m == null || m.likelihood < 0.5)) continue;
      final a = atan2(p[0]!.y - p[1]!.y, p[0]!.x - p[1]!.x);
      final b = atan2(p[2]!.y - p[1]!.y, p[2]!.x - p[1]!.x);
      var angle = (a - b).abs() * 180 / pi;
      if (angle > 180) angle = 360 - angle;
      angles.add(angle);
    }
    if (angles.isEmpty) return null;
    return angles.reduce((a, b) => a + b) / angles.length;
  }

  Future<void> finish() async {
    done = true;
    await Alarm.stop(widget.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    camera?.dispose();
    detector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = camera;
    return PopScope(
      canPop: done,
      child: Scaffold(
        body: Container(
          decoration: background,
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            child: Column(
              children: [
                Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('$count/$goal', style: const TextStyle(fontSize: 64)),
                LinearProgressIndicator(value: count / goal, minHeight: 10),
                const SizedBox(height: 8),
                Text(failed ? 'Kamera ishlamadi' : hint),
                if (failed)
                  FilledButton(onPressed: finish, child: const Text('Budilnikni o\'chirish')),
                const SizedBox(height: 12),
                Expanded(
                  child: c == null
                      ? const Center(child: CircularProgressIndicator())
                      : Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: CameraPreview(c),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
