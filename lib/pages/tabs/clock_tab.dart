import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/alarm_item.dart';
import '../../theme/app_theme.dart';

class ClockTab extends StatefulWidget {
  const ClockTab({
    super.key,
    required this.isActive,
    required this.stats,
    required this.onPracticeMission,
  });

  final bool isActive;
  final WakeUpStats stats;
  final VoidCallback onPracticeMission;

  @override
  State<ClockTab> createState() => _ClockTabState();
}

class _ClockTabState extends State<ClockTab> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(ClockTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (widget.isActive) {
      _now = DateTime.now();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static const _months = [
    'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
    'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
  ];
  static const _weekdays = [
    'Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba',
  ];

  @override
  Widget build(BuildContext context) {
    final dateStr =
        '${_weekdays[_now.weekday - 1]}, ${_now.day}-${_months[_now.month - 1]}';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface.withValues(alpha: 0.6),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  blurRadius: 36,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: CustomPaint(size: const Size(220, 220), painter: _ClockDialPainter(_now)),
          ),
          const SizedBox(height: 22),
          Text(
            '${formatHm(_now)}:${twoDigits(_now.second)}',
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w200,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            dateStr,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
          ),
          const SizedBox(height: 26),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Uyg\'onish statistikasi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statTile(
                      icon: Icons.local_fire_department,
                      color: AppColors.accent,
                      value: '${widget.stats.streakDays}',
                      label: 'Kun seriya',
                    ),
                    const SizedBox(width: 10),
                    _statTile(
                      icon: Icons.task_alt,
                      color: AppColors.success,
                      value: '${widget.stats.totalCompleted}',
                      label: 'Uyg\'onish',
                    ),
                    const SizedBox(width: 10),
                    _statTile(
                      icon: Icons.fitness_center,
                      color: AppColors.info,
                      value: '${widget.stats.totalReps}',
                      label: 'Jami mashq',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onPracticeMission,
                    icon: const Icon(Icons.camera_alt_outlined, color: AppColors.accentGold),
                    label: const Text(
                      'AI mashqni sinab ko\'rish',
                      style: TextStyle(color: AppColors.accentGold),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: const BorderSide(color: AppColors.accentSoft),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClockDialPainter extends CustomPainter {
  _ClockDialPainter(this.now);

  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;

    Offset at(double turn, double length) =>
        center + Offset(sin(turn * 2 * pi), -cos(turn * 2 * pi)) * length;

    void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
          a,
          b,
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    for (var i = 0; i < 60; i++) {
      final isHour = i % 5 == 0;
      line(
        at(i / 60, isHour ? r - 16 : r - 9),
        at(i / 60, r - 4),
        isHour ? Colors.white70 : Colors.white24,
        isHour ? 2.5 : 1.2,
      );
    }

    line(center, at((now.hour % 12 + now.minute / 60) / 12, r * 0.48), Colors.white, 6);
    line(center, at((now.minute + now.second / 60) / 60, r * 0.72), Colors.white70, 4);
    line(center, at(now.second / 60, r * 0.82), AppColors.accent, 2);
    canvas.drawCircle(center, 6, Paint()..color = AppColors.accent);
  }

  @override
  bool shouldRepaint(_ClockDialPainter oldDelegate) => oldDelegate.now != now;
}
