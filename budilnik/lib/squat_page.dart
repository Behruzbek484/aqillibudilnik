import 'dart:math';
import 'package:alarm/alarm.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class SquatPage extends StatefulWidget {
  const SquatPage({super.key, required this.id});

  final int id;

  @override
  State<SquatPage> createState() => _SquatPageState();
}

class _SquatPageState extends State<SquatPage> {
  final detector = PoseDetector(options: PoseDetectorOptions());
  CameraController? camera;
  int count = 0;
  bool busy = false;
  bool down = false;
  bool done = false;
  bool failed = false;
  String hint = 'Butun tanangiz ko\'rinsin';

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
      final angle = poses.isEmpty ? null : kneeAngle(poses.first);
      if (angle == null) {
        setState(() => hint = 'Orqaroqqa turing, oyoqlaringiz ko\'rinsin');
      } else if (!down && angle < 100) {
        setState(() {
          down = true;
          hint = 'Endi turing';
        });
      } else if (down && angle > 160) {
        setState(() {
          down = false;
          count++;
          hint = 'O\'tiring';
        });
        if (count >= 10) finish();
      }
    } catch (e) {
      if (mounted) setState(() => failed = true);
    } finally {
      busy = false;
    }
  }

  double? kneeAngle(Pose pose) {
    final sides = [
      [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
      [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
    ];
    final angles = <double>[];
    for (final side in sides) {
      final p = side.map((type) => pose.landmarks[type]).toList();
      if (p.any((m) => m == null || m.likelihood < 0.6)) continue;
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
        body: SafeArea(
          child: Column(
            children: [
              Text('$count/10', style: const TextStyle(fontSize: 72)),
              Text(failed ? 'Kamera ishlamadi' : hint),
              if (failed)
                FilledButton(onPressed: finish, child: const Text('Budilnikni o\'chirish')),
              const SizedBox(height: 16),
              Expanded(
                child: c == null
                    ? const Center(child: CircularProgressIndicator())
                    : Center(child: CameraPreview(c)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
