import 'package:budilnik/models/alarm_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AlarmItem', () {
    test('nextTriggerDateTime schedules today if in future', () {
      final now = DateTime(2026, 5, 10, 7, 0);
      const item = AlarmItem(id: 1, hour: 8, minute: 30);
      expect(item.nextTriggerDateTime(now), DateTime(2026, 5, 10, 8, 30));
    });

    test('nextTriggerDateTime schedules tomorrow if time already passed', () {
      final now = DateTime(2026, 5, 10, 9, 0);
      const item = AlarmItem(id: 1, hour: 8, minute: 30);
      expect(item.nextTriggerDateTime(now), DateTime(2026, 5, 11, 8, 30));
    });

    test('nextTriggerDateTime respects repeatDays', () {
      // 2026-05-10 is Sunday (weekday == 7)
      final now = DateTime(2026, 5, 10, 9, 0);
      const item = AlarmItem(
        id: 2,
        hour: 7,
        minute: 0,
        repeatDays: [1, 3, 5], // Mon, Wed, Fri
      );
      expect(item.nextTriggerDateTime(now), DateTime(2026, 5, 11, 7, 0));
    });

    test('repeatSummary formats weekdays and everyday', () {
      const weekdays = AlarmItem(id: 1, hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5]);
      const daily = AlarmItem(id: 2, hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7]);
      const once = AlarmItem(id: 3, hour: 7, minute: 0);
      expect(weekdays.repeatSummary, 'Ish kunlari');
      expect(daily.repeatSummary, 'Har kuni');
      expect(once.repeatSummary, 'Bir marta');
    });

    test('JSON roundtrip preserves fields', () {
      const original = AlarmItem(
        id: 5,
        hour: 6,
        minute: 45,
        enabled: false,
        label: 'Sport',
        repeatDays: [1, 3, 5],
        mission: AlarmMission.squat,
        difficulty: MissionDifficulty.hard,
        vibrate: false,
        fadeIn: true,
        snoozeMinutes: 10,
      );
      final restored = AlarmItem.fromJson(original.toJson());
      expect(restored.id, 5);
      expect(restored.hour, 6);
      expect(restored.minute, 45);
      expect(restored.enabled, false);
      expect(restored.label, 'Sport');
      expect(restored.repeatDays, [1, 3, 5]);
      expect(restored.mission, AlarmMission.squat);
      expect(restored.difficulty, MissionDifficulty.hard);
      expect(restored.vibrate, false);
      expect(restored.fadeIn, true);
      expect(restored.snoozeMinutes, 10);
    });
  });

  group('WakeUpStats', () {
    test('increments streak on consecutive days', () {
      const initial = WakeUpStats();
      final day1 = initial.recordWakeUp(10, DateTime(2026, 5, 10, 7, 0));
      expect(day1.streakDays, 1);
      expect(day1.totalCompleted, 1);
      expect(day1.totalReps, 10);

      final day2 = day1.recordWakeUp(15, DateTime(2026, 5, 11, 7, 0));
      expect(day2.streakDays, 2);
      expect(day2.totalCompleted, 2);
      expect(day2.totalReps, 25);

      // Same day doesn't double-increment streak
      final sameDay = day2.recordWakeUp(5, DateTime(2026, 5, 11, 8, 0));
      expect(sameDay.streakDays, 2);
      expect(sameDay.totalCompleted, 3);
    });
  });
}
