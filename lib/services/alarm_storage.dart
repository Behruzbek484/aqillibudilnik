import 'dart:convert';
import 'package:alarm/alarm.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/alarm_item.dart';

class AlarmStorage {
  static const _alarmsKey = 'smart_alarms_v1';
  static const _statsKey = 'wakeup_stats_v1';

  static Future<List<AlarmItem>> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_alarmsKey);
    if (raw == null || raw.isEmpty) {
      // Sync with any existing native alarms if migrating from v1/v2
      final native = await Alarm.getAlarms();
      if (native.isEmpty) return [];
      final migrated = native
          .where((a) => a.id < 9000)
          .map((a) => AlarmItem(
                id: a.id,
                hour: a.dateTime.hour,
                minute: a.dateTime.minute,
              ))
          .toList();
      await saveAlarmsList(migrated);
      return migrated;
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    final items = decoded
        .map((e) => AlarmItem.fromJson(e as Map<String, dynamic>))
        .toList();
    items.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    return items;
  }

  static Future<void> saveAlarmsList(List<AlarmItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_alarmsKey, encoded);
  }

  static Future<int> nextAvailableId(List<AlarmItem> existing) async {
    final used = existing.map((e) => e.id).toSet();
    var id = 1;
    while (used.contains(id)) {
      id++;
    }
    return id;
  }

  static Future<void> scheduleNativeAlarm(AlarmItem item, {DateTime? overrideTime}) async {
    if (!item.enabled && overrideTime == null) {
      await Alarm.stop(item.id);
      return;
    }
    final target = overrideTime ?? item.nextTriggerDateTime();
    final title = item.label.trim().isEmpty ? 'Uyg\'onish vaqti!' : item.label.trim();
    final body = item.mission == AlarmMission.none
        ? 'Budilnik jiringlamoqda'
        : '${item.mission.title} mashqini bajaring';

    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: item.id,
        dateTime: target,
        assetAudioPath: null,
        loopAudio: true,
        vibrate: item.vibrate,
        androidFullScreenIntent: true,
        androidStopAlarmOnTermination: false,
        volumeSettings: item.fadeIn
            ? const VolumeSettings.fade(
                volume: 1.0,
                fadeDuration: Duration(seconds: 12),
                volumeEnforced: true,
              )
            : const VolumeSettings.fixed(
                volume: 1.0,
                volumeEnforced: true,
              ),
        notificationSettings: NotificationSettings(
          title: title,
          body: body,
        ),
      ),
    );
  }

  static Future<void> cancelNativeAlarm(int id) async {
    await Alarm.stop(id);
  }

  static Future<WakeUpStats> loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_statsKey);
    if (raw == null || raw.isEmpty) return const WakeUpStats();
    return WakeUpStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<WakeUpStats> recordWakeUp(int reps) async {
    final current = await loadStats();
    final updated = current.recordWakeUp(reps);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_statsKey, jsonEncode(updated.toJson()));
    return updated;
  }
}
