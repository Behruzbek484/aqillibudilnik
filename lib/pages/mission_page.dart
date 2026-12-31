import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../models/alarm_item.dart';
import '../services/alarm_storage.dart';
import '../theme/app_theme.dart';

class MissionPage extends StatefulWidget {
  const MissionPage({
    super.key,
    required this.alarmId,
    this.alarmItem,
    this.previewMode = false,
  });

  final int alarmId;
  final AlarmItem? alarmItem;
  final bool previewMode;

  @override
  State<MissionPage> createState() => _MissionPageState();
}

class _MissionPageState extends State<MissionPage> with SingleTickerProviderStateMixin {
  final _random = Random();
  late AlarmMission _activeMission;
  late MissionDifficulty _difficulty;
  late int _goal;

  // Pose detection state
  PoseDetector? _detector;
  CameraController? _camera;
  CameraDescription? _cameraDesc;
  Pose? _latestPose;
  Size? _imageSize;
  bool _busy = false;
  bool _down = false;
  bool _done = false;
  bool _cameraFailed = false;
  int _count = 0;
  String _hint = 'Butun tanangiz kamerada ko\'rinsin';

  // Math challenge state
  bool _useMathMode = false;
  int _mathA = 0;
  int _mathB = 0;
  int _mathC = 0;
  String _mathOp = '+';
  int _mathAnswer = 0;
  String _mathInput = '';
  bool _mathError = false;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    final item = widget.alarmItem;
    final requested = item?.mission ?? AlarmMission.random;
    _difficulty = item?.difficulty ?? MissionDifficulty.medium;

    if (requested == AlarmMission.random) {
      const cameraMissions = [
        AlarmMission.squat,
        AlarmMission.handsUp,
        AlarmMission.jumpingJacks,
      ];
      _activeMission = cameraMissions[_random.nextInt(cameraMissions.length)];
    } else {
      _activeMission = requested;
    }

    _goal = _difficulty.repsFor(_activeMission);

    if (_activeMission == AlarmMission.math) {
      _useMathMode = true;
      _generateMathProblem();
    } else if (_activeMission != AlarmMission.none) {
      _detector = PoseDetector(
        options: PoseDetectorOptions(mode: PoseDetectionMode.stream),
      );
      _startCamera();
    }
  }

  void _generateMathProblem() {
    if (_difficulty == MissionDifficulty.easy) {
      _mathA = 12 + _random.nextInt(38);
      _mathB = 11 + _random.nextInt(35);
      _mathOp = '+';
      _mathAnswer = _mathA + _mathB;
      _mathC = 0;
    } else if (_difficulty == MissionDifficulty.medium) {
      _mathA = 4 + _random.nextInt(8);
      _mathB = 4 + _random.nextInt(8);
      _mathC = 5 + _random.nextInt(25);
      _mathOp = '×';
      _mathAnswer = _mathA * _mathB + _mathC;
    } else {
      _mathA = 11 + _random.nextInt(9);
      _mathB = 6 + _random.nextInt(7);
      _mathC = 10 + _random.nextInt(30);
      _mathOp = '×';
      _mathAnswer = _mathA * _mathB - _mathC;
    }
    _mathInput = '';
    _mathError = false;
  }

  String get _mathQuestionText {
    if (_difficulty == MissionDifficulty.easy) {
      return '$_mathA + $_mathB = ?';
    }
    if (_difficulty == MissionDifficulty.medium) {
      return '$_mathA × $_mathB + $_mathC = ?';
    }
    return '$_mathA × $_mathB - $_mathC = ?';
  }

  void _onMathKey(String key) {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() {
      _mathError = false;
      if (key == 'C') {
        _mathInput = '';
      } else if (key == '⌫') {
        if (_mathInput.isNotEmpty) {
          _mathInput = _mathInput.substring(0, _mathInput.length - 1);
        }
      } else if (_mathInput.length < 5) {
        _mathInput += key;
      }
    });
  }

  void _submitMath() {
    if (_done || _mathInput.isEmpty) return;
    final parsed = int.tryParse(_mathInput);
    if (parsed == _mathAnswer) {
      HapticFeedback.mediumImpact();
      setState(() {
        _count++;
        if (_count >= _goal) {
          _finish();
        } else {
          _generateMathProblem();
        }
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _mathError = true;
        _mathInput = '';
      });
    }
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _activateMathFallback();
        return;
      }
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
      _cameraDesc = front;
      setState(() => _camera = controller);
      await controller.startImageStream((image) => _processFrame(image, front.sensorOrientation));
    } catch (_) {
      _activateMathFallback();
    }
  }

  void _activateMathFallback() {
    if (!mounted) return;
    setState(() {
      _cameraFailed = true;
      if (!widget.previewMode) {
        _useMathMode = true;
        _activeMission = AlarmMission.math;
        _goal = _difficulty.repsFor(AlarmMission.math);
        _count = 0;
        _generateMathProblem();
      }
    });
  }

  InputImage? _buildInputImage(CameraImage image, int degrees) {
    final rotation = InputImageRotationValue.fromRawValue(degrees) ??
        InputImageRotation.rotation270deg;

    final format = InputImageFormatValue.fromRawValue(image.format.raw) ??
        InputImageFormat.nv21;

    final Uint8List bytes;
    if (image.planes.length == 1) {
      bytes = image.planes.first.bytes;
    } else {
      final buffer = WriteBuffer();
      for (final plane in image.planes) {
        buffer.putUint8List(plane.bytes);
      }
      bytes = buffer.done().buffer.asUint8List();
    }

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  Future<void> _processFrame(CameraImage image, int degrees) async {
    if (_busy || _done || _detector == null) return;
    _busy = true;
    try {
      final input = _buildInputImage(image, degrees);
      if (input == null) return;
      final poses = await _detector!.processImage(input);
      if (!mounted || _done) return;

      final pose = poses.isEmpty ? null : poses.first;
      final state = pose == null ? null : _evaluatePose(pose);

      setState(() {
        _latestPose = pose;
        _imageSize = Size(image.width.toDouble(), image.height.toDouble());
        if (state == null) {
          _hint = 'Orqaroqqa turing, tanangiz to\'liq ko\'rinsin';
        } else if (!_down && state == true) {
          _down = true;
          _hint = _activeMission == AlarmMission.squat
              ? 'Zo\'r! Endi yuqoriga turing'
              : 'Zo\'r! Endi boshlang\'ich holatga qayting';
        } else if (_down && state == false) {
          _down = false;
          _count++;
          HapticFeedback.mediumImpact();
          _hint = _count >= _goal ? 'Ajoyib! Bajarildi!' : 'Davom eting!';
        }
      });

      if (_count >= _goal) {
        await _finish();
      }
    } catch (_) {
      // Ignore transient frame errors to keep stream alive
    } finally {
      _busy = false;
    }
  }

  bool? _evaluatePose(Pose pose) {
    PoseLandmark? point(PoseLandmarkType type) {
      final m = pose.landmarks[type];
      return m == null || m.likelihood < 0.5 ? null : m;
    }

    if (_activeMission == AlarmMission.squat) {
      final angle = _kneeAngle(pose);
      if (angle == null) return null;
      if (angle < 118) return true;
      if (angle > 155) return false;
      return _down;
    }

    final ls = point(PoseLandmarkType.leftShoulder);
    final rs = point(PoseLandmarkType.rightShoulder);
    final lw = point(PoseLandmarkType.leftWrist);
    final rw = point(PoseLandmarkType.rightWrist);
    if (ls == null || rs == null || lw == null || rw == null) return null;

    final handsUp = lw.y < ls.y && rw.y < rs.y;
    final handsDown = lw.y > ls.y && rw.y > rs.y;

    if (_activeMission == AlarmMission.handsUp) {
      if (handsUp) return true;
      if (handsDown) return false;
      return _down;
    }

    final la = point(PoseLandmarkType.leftAnkle);
    final ra = point(PoseLandmarkType.rightAnkle);
    if (la == null || ra == null) return null;
    final spread = (la.x - ra.x).abs() / max((ls.x - rs.x).abs(), 1.0);
    if (handsUp && spread > 1.35) return true;
    if (handsDown && spread < 1.2) return false;
    return _down;
  }

  double? _kneeAngle(Pose pose) {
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

  Future<void> _snooze() async {
    final item = widget.alarmItem;
    if (item == null || item.snoozeMinutes <= 0 || _done) return;
    _done = true;
    await _stopCameraStream();
    await AlarmStorage.cancelNativeAlarm(widget.alarmId);
    final nextTime = DateTime.now().add(Duration(minutes: item.snoozeMinutes));
    await AlarmStorage.scheduleNativeAlarm(item, overrideTime: nextTime);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _finish() async {
    if (_done) return;
    _done = true;
    await _stopCameraStream();

    if (!widget.previewMode) {
      await AlarmStorage.cancelNativeAlarm(widget.alarmId);
      await AlarmStorage.recordWakeUp(_goal);

      final item = widget.alarmItem;
      if (item != null && item.repeatDays.isNotEmpty) {
        await AlarmStorage.scheduleNativeAlarm(item);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _stopCameraStream() async {
    final c = _camera;
    if (c != null && c.value.isStreamingImages) {
      try {
        await c.stopImageStream();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    final c = _camera;
    if (c != null) {
      if (c.value.isStreamingImages) {
        c.stopImageStream().then((_) => c.dispose()).catchError((_) {});
      } else {
        c.dispose();
      }
    }
    _detector?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.alarmItem;
    final canSnooze = !widget.previewMode && item != null && item.snoozeMinutes > 0;

    return PopScope(
      canPop: widget.previewMode || _done,
      child: Scaffold(
        body: Container(
          decoration: appBackground,
          width: double.infinity,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                children: [
                  _buildHeader(item),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _activeMission == AlarmMission.none
                        ? _buildSimpleDismissView()
                        : _useMathMode
                            ? _buildMathView()
                            : _buildCameraView(),
                  ),
                  if (canSnooze) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _snooze,
                        icon: const Icon(Icons.snooze, color: AppColors.textSecondary),
                        label: Text(
                          '${item.snoozeMinutes} daqiqaga kechiktirish',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AlarmItem? item) {
    final label = item?.label.trim();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_activeMission.icon, color: AppColors.accentGold, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    _activeMission.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (label != null && label.isNotEmpty)
                Text(
                  label,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
            ],
          ),
        ),
        if (widget.previewMode)
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }

  Widget _buildProgressHeader() {
    final progress = _goal == 0 ? 1.0 : (_count / _goal).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _useMathMode ? 'Yechilgan misollar' : 'Bajarilgan mashqlar',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
              ),
              Text(
                '$_count / $_goal',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentGold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.surfaceLight,
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            ),
          ),
          if (!_useMathMode) ...[
            const SizedBox(height: 10),
            Text(
              _cameraFailed ? 'Kamera ishlamadi' : _hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCameraView() {
    final c = _camera;
    return Column(
      children: [
        _buildProgressHeader(),
        const SizedBox(height: 14),
        Expanded(
          child: _cameraFailed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.videocam_off, size: 56, color: AppColors.danger),
                      const SizedBox(height: 12),
                      const Text('Kameraga ulanib bo\'lmadi'),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _finish,
                        child: const Text('Yopish'),
                      ),
                    ],
                  ),
                )
              : c == null || !c.value.isInitialized
                  ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: c.value.previewSize?.height ?? 480,
                              height: c.value.previewSize?.width ?? 640,
                              child: CameraPreview(c),
                            ),
                          ),
                          if (_latestPose != null && _imageSize != null)
                            CustomPaint(
                              painter: _PosePainter(
                                pose: _latestPose!,
                                imageSize: _imageSize!,
                                isFront: _cameraDesc?.lensDirection == CameraLensDirection.front,
                              ),
                            ),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildMathView() {
    return Column(
      children: [
        _buildProgressHeader(),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: _mathError ? AppColors.danger : AppColors.border,
              width: _mathError ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                _mathQuestionText,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _mathInput.isEmpty ? 'Javob...' : _mathInput,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: _mathInput.isEmpty ? AppColors.textSecondary : AppColors.accentGold,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (_mathError)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Noto\'g\'ri javob, qayta urinib ko\'ring',
                    style: TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.65,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final key in ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', '⌫'])
                Material(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _onMathKey(key),
                    child: Center(
                      child: Text(
                        key,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: key == 'C' ? AppColors.danger : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _submitMath,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text('Tekshirish', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }

  Widget _buildSimpleDismissView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.06).animate(_pulseController),
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accentSoft,
                border: Border.all(color: AppColors.accent, width: 2),
              ),
              child: const Icon(Icons.alarm_on, size: 64, color: AppColors.accentGold),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            formatHm(DateTime.now()),
            style: const TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.w200,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 240,
            child: FilledButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Budilnikni o\'chirish'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosePainter extends CustomPainter {
  _PosePainter({
    required this.pose,
    required this.imageSize,
    required this.isFront,
  });

  final Pose pose;
  final Size imageSize;
  final bool isFront;

  static const _connections = [
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
    (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
    (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
    (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
    (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
    (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
  ];

  Offset _mapPoint(PoseLandmark landmark, Size canvasSize) {
    // Camera sensor is usually rotated 90/270 deg in portrait
    final double imgW = imageSize.height;
    final double imgH = imageSize.width;
    final scale = max(canvasSize.width / imgW, canvasSize.height / imgH);
    final dx = (canvasSize.width - imgW * scale) / 2;
    final dy = (canvasSize.height - imgH * scale) / 2;

    double x = landmark.x * scale + dx;
    final double y = landmark.y * scale + dy;
    if (isFront) {
      x = canvasSize.width - x;
    }
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.accentGold.withValues(alpha: 0.85)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..color = AppColors.success
      ..style = PaintingStyle.fill;

    for (final (aType, bType) in _connections) {
      final a = pose.landmarks[aType];
      final b = pose.landmarks[bType];
      if (a == null || b == null || a.likelihood < 0.5 || b.likelihood < 0.5) continue;
      canvas.drawLine(_mapPoint(a, size), _mapPoint(b, size), linePaint);
    }

    for (final landmark in pose.landmarks.values) {
      if (landmark.likelihood < 0.5) continue;
      canvas.drawCircle(_mapPoint(landmark, size), 5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_PosePainter oldDelegate) => oldDelegate.pose != pose;
}
