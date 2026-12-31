import 'dart:async';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class WorldTab extends StatefulWidget {
  const WorldTab({super.key, required this.isActive});

  final bool isActive;

  @override
  State<WorldTab> createState() => _WorldTabState();
}

class _WorldTabState extends State<WorldTab> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  String _query = '';

  static const _cities = [
    ('Toshkent', 'O\'zbekiston', 5.0, ''),
    ('Makka', 'Saudiya Arabistoni', 3.0, ''),
    ('Istanbul', 'Turkiya', 3.0, ''),
    ('Dubay', 'BAA', 4.0, ''),
    ('Moskva', 'Rossiya', 3.0, ''),
    ('Olmaota', 'Qozog\'iston', 5.0, ''),
    ('Dehli', 'Hindiston', 5.5, ''),
    ('Seul', 'Janubiy Koreya', 9.0, ''),
    ('Tokio', 'Yaponiya', 9.0, ''),
    ('Myunxen', 'Germaniya', 1.0, 'eu'),
    ('London', 'Buyuk Britaniya', 0.0, 'eu'),
    ('Nyu-York', 'AQSH', -5.0, 'us'),
  ];

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(WorldTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (widget.isActive) {
      _now = DateTime.now();
      _timer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime _sunday(int year, int month, int number, int utcHour) {
    if (number == 0) {
      final last = DateTime.utc(year, month + 1, 0, utcHour);
      return last.subtract(Duration(days: last.weekday % 7));
    }
    final first = DateTime.utc(year, month, 1, utcHour);
    return first.add(Duration(days: (7 - first.weekday) % 7 + 7 * (number - 1)));
  }

  DateTime _cityTime(double offset, String zone) {
    final utc = _now.toUtc();
    var summer = false;
    if (zone == 'eu') {
      summer = utc.isAfter(_sunday(utc.year, 3, 0, 1)) &&
          utc.isBefore(_sunday(utc.year, 10, 0, 1));
    } else if (zone == 'us') {
      summer = utc.isAfter(_sunday(utc.year, 3, 2, 7)) &&
          utc.isBefore(_sunday(utc.year, 11, 1, 6));
    }
    return utc.add(Duration(minutes: (offset * 60).round() + (summer ? 60 : 0)));
  }

  @override
  Widget build(BuildContext context) {
    final localOffsetMin = _now.timeZoneOffset.inMinutes;
    final filtered = _cities.where((c) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.$1.toLowerCase().contains(q) || c.$2.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v.trim()),
          decoration: InputDecoration(
            hintText: 'Shahar yoki davlat qidirish...',
            prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, idx) {
              final (city, country, offset, zone) = filtered[idx];
              final t = _cityTime(offset, zone);
              final isDay = t.hour >= 6 && t.hour < 19;

              final cityOffsetMin = t.difference(_now.toUtc()).inMinutes;
              final diffHours = ((cityOffsetMin - localOffsetMin) / 60).round();
              final diffLabel = diffHours == 0
                  ? 'Mahalliy vaqt'
                  : diffHours > 0
                      ? '+$diffHours soat'
                      : '$diffHours soat';

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                      color: isDay ? AppColors.accentGold : AppColors.info,
                      size: 24,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(city, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                          Text(
                            '$country · $diffLabel',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatHm(t),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w300,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
