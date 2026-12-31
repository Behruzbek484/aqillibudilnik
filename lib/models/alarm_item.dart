import 'package:flutter/material.dart';

enum AlarmMission {
  random,
  squat,
  handsUp,
  jumpingJacks,
  math,
  none;

  String get title {
    switch (this) {
      case AlarmMission.random:
        return 'Tasodifiy AI';
      case AlarmMission.squat:
        return 'O\'tirib-turish';
      case AlarmMission.handsUp:
        return 'Qo\'l ko\'tarish';
      case AlarmMission.jumpingJacks:
        return 'Sakrab ochish';
      case AlarmMission.math:
        return 'Matematika';
      case AlarmMission.none:
        return 'Oddiy';
    }
  }

  String get subtitle {
    switch (this) {
      case AlarmMission.random:
        return 'Har safar yangi kamera mashqi';
      case AlarmMission.squat:
        return 'Kamera orqali o\'tirib-turish';
      case AlarmMission.handsUp:
        return 'Ikki qo\'lni yuqoriga ko\'tarish';
      case AlarmMission.jumpingJacks:
        return 'Sakrab qo\'l-oyoqni ochish';
      case AlarmMission.math:
        return 'Misol yechib o\'chirish';
      case AlarmMission.none:
        return 'Mashqsiz tugma bilan o\'chirish';
    }
  }

  IconData get icon {
    switch (this) {
      case AlarmMission.random:
        return Icons.auto_awesome;
      case AlarmMission.squat:
        return Icons.fitness_center;
      case AlarmMission.handsUp:
        return Icons.accessibility_new;
      case AlarmMission.jumpingJacks:
        return Icons.directions_run;
      case AlarmMission.math:
        return Icons.calculate_outlined;
      case AlarmMission.none:
        return Icons.alarm_off;
    }
  }
}

enum MissionDifficulty {
  easy,
  medium,
  hard;

  String get label {
    switch (this) {
      case MissionDifficulty.easy:
        return 'Oson';
      case MissionDifficulty.medium:
        return 'O\'rta';
      case MissionDifficulty.hard:
        return 'Qiyin';
    }
  }

  int repsFor(AlarmMission mission) {
    switch (mission) {
      case AlarmMission.math:
        return switch (this) {
          MissionDifficulty.easy => 2,
          MissionDifficulty.medium => 3,
          MissionDifficulty.hard => 5,
        };
      case AlarmMission.handsUp:
        return switch (this) {
          MissionDifficulty.easy => 8,
          MissionDifficulty.medium => 12,
          MissionDifficulty.hard => 18,
        };
      case AlarmMission.none:
        return 0;
      default:
        return switch (this) {
          MissionDifficulty.easy => 5,
          MissionDifficulty.medium => 10,
          MissionDifficulty.hard => 15,
        };
    }
  }
}

class AlarmItem {
  const AlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    this.enabled = true,
    this.label = '',
    this.repeatDays = const [],
    this.mission = AlarmMission.random,
    this.difficulty = MissionDifficulty.medium,
    this.vibrate = true,
    this.fadeIn = true,
    this.snoozeMinutes = 5,
  });

  final int id;
  final int hour;
  final int minute;
  final bool enabled;
  final String label;
  final List<int> repeatDays; // 1 = Mon ... 7 = Sun
  final AlarmMission mission;
  final MissionDifficulty difficulty;
  final bool vibrate;
  final bool fadeIn;
  final int snoozeMinutes;

  AlarmItem copyWith({
    int? id,
    int? hour,
    int? minute,
    bool? enabled,
    String? label,
    List<int>? repeatDays,
    AlarmMission? mission,
    MissionDifficulty? difficulty,
    bool? vibrate,
    bool? fadeIn,
    int? snoozeMinutes,
  }) {
    return AlarmItem(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
      label: label ?? this.label,
      repeatDays: repeatDays ?? this.repeatDays,
      mission: mission ?? this.mission,
      difficulty: difficulty ?? this.difficulty,
      vibrate: vibrate ?? this.vibrate,
      fadeIn: fadeIn ?? this.fadeIn,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    );
  }

  /// Computes the next DateTime this alarm should ring after [from].
  DateTime nextTriggerDateTime([DateTime? from]) {
    final now = from ?? DateTime.now();
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);

    if (repeatDays.isEmpty) {
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    for (var offset = 0; offset <= 7; offset++) {
      final check = candidate.add(Duration(days: offset));
      if (repeatDays.contains(check.weekday) && check.isAfter(now)) {
        return check;
      }
    }
    return candidate.add(const Duration(days: 1));
  }

  String get repeatSummary {
    if (repeatDays.isEmpty) return 'Bir marta';
    final sorted = [...repeatDays]..sort();
    if (sorted.length == 7) return 'Har kuni';
    if (sorted.length == 5 &&
        sorted.every((d) => d >= 1 && d <= 5)) {
      return 'Ish kunlari';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return 'Dam olish';
    }
    const names = {
      1: 'Du',
      2: 'Se',
      3: 'Ch',
      4: 'Pa',
      5: 'Ju',
      6: 'Sh',
      7: 'Ya',
    };
    return sorted.map((d) => names[d] ?? '').join(', ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
        'label': label,
        'repeatDays': repeatDays,
        'mission': mission.name,
        'difficulty': difficulty.name,
        'vibrate': vibrate,
        'fadeIn': fadeIn,
        'snoozeMinutes': snoozeMinutes,
      };

  factory AlarmItem.fromJson(Map<String, dynamic> json) {
    return AlarmItem(
      id: json['id'] as int,
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      enabled: json['enabled'] as bool? ?? true,
      label: json['label'] as String? ?? '',
      repeatDays: (json['repeatDays'] as List<dynamic>? ?? [])
          .map((e) => e as int)
          .toList(),
      mission: AlarmMission.values.firstWhere(
        (m) => m.name == json['mission'],
        orElse: () => AlarmMission.random,
      ),
      difficulty: MissionDifficulty.values.firstWhere(
        (d) => d.name == json['difficulty'],
        orElse: () => MissionDifficulty.medium,
      ),
      vibrate: json['vibrate'] as bool? ?? true,
      fadeIn: json['fadeIn'] as bool? ?? true,
      snoozeMinutes: json['snoozeMinutes'] as int? ?? 5,
    );
  }
}

class WakeUpStats {
  const WakeUpStats({
    this.streakDays = 0,
    this.totalCompleted = 0,
    this.totalReps = 0,
    this.lastWakeDate,
  });

  final int streakDays;
  final int totalCompleted;
  final int totalReps;
  final String? lastWakeDate; // YYYY-MM-DD

  WakeUpStats recordWakeUp(int reps, [DateTime? now]) {
    final d = now ?? DateTime.now();
    final todayStr = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final yesterday = d.subtract(const Duration(days: 1));
    final yesterdayStr =
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

    int nextStreak = streakDays;
    if (lastWakeDate == todayStr) {
      nextStreak = streakDays == 0 ? 1 : streakDays;
    } else if (lastWakeDate == yesterdayStr) {
      nextStreak = streakDays + 1;
    } else {
      nextStreak = 1;
    }

    return WakeUpStats(
      streakDays: nextStreak,
      totalCompleted: totalCompleted + 1,
      totalReps: totalReps + reps,
      lastWakeDate: todayStr,
    );
  }

  Map<String, dynamic> toJson() => {
        'streakDays': streakDays,
        'totalCompleted': totalCompleted,
        'totalReps': totalReps,
        'lastWakeDate': lastWakeDate,
      };

  factory WakeUpStats.fromJson(Map<String, dynamic> json) => WakeUpStats(
        streakDays: json['streakDays'] as int? ?? 0,
        totalCompleted: json['totalCompleted'] as int? ?? 0,
        totalReps: json['totalReps'] as int? ?? 0,
        lastWakeDate: json['lastWakeDate'] as String?,
      );
}
