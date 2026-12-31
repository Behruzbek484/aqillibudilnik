import 'dart:async';
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/alarm_item.dart';
import '../services/alarm_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/alarm_editor_sheet.dart';
import 'mission_page.dart';
import 'tabs/clock_tab.dart';
import 'tabs/timer_tab.dart';
import 'tabs/world_tab.dart';

final navKey = GlobalKey<NavigatorState>();

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<AlarmItem> _alarms = [];
  WakeUpStats _stats = const WakeUpStats();
  StreamSubscription<AlarmSet>? _ringSub;
  bool _missionOpen = false;
  bool _permissionsMissing = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadData();
    await _requestPermissions();

    _ringSub = Alarm.ringing.listen((alarmSet) async {
      if (_missionOpen || alarmSet.alarms.isEmpty) return;
      await _openMissionFor(alarmSet.alarms.first.id);
    });
  }

  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.camera,
      Permission.notification,
      Permission.scheduleExactAlarm,
      Permission.systemAlertWindow,
    ].request();

    final missing = statuses[Permission.notification]?.isGranted != true ||
        statuses[Permission.camera]?.isGranted != true;
    if (mounted) {
      setState(() => _permissionsMissing = missing);
    }
  }

  Future<void> _loadData() async {
    final list = await AlarmStorage.loadAlarms();
    final stats = await AlarmStorage.loadStats();
    if (mounted) {
      setState(() {
        _alarms = list;
        _stats = stats;
      });
    }
  }

  Future<void> _openMissionFor(int alarmId) async {
    if (_missionOpen) return;
    _missionOpen = true;
    AlarmItem? matched;
    for (final a in _alarms) {
      if (a.id == alarmId) {
        matched = a;
        break;
      }
    }
    await navKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => MissionPage(alarmId: alarmId, alarmItem: matched),
      ),
    );
    _missionOpen = false;
    await _loadData();
  }

  Future<void> _openEditor({AlarmItem? existing}) async {
    final newId = await AlarmStorage.nextAvailableId(_alarms);
    if (!mounted) return;
    final result = await showModalBottomSheet<AlarmItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AlarmEditorSheet(existing: existing, newId: newId),
    );
    if (result == null) return;

    final updated = [..._alarms];
    final idx = updated.indexWhere((a) => a.id == result.id);
    if (idx >= 0) {
      updated[idx] = result;
    } else {
      updated.add(result);
    }
    updated.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));

    await AlarmStorage.saveAlarmsList(updated);
    await AlarmStorage.scheduleNativeAlarm(result);
    await _loadData();
  }

  Future<void> _toggleAlarm(AlarmItem item, bool enabled) async {
    final updatedItem = item.copyWith(enabled: enabled);
    final updated = _alarms.map((a) => a.id == item.id ? updatedItem : a).toList();
    setState(() => _alarms = updated);
    await AlarmStorage.saveAlarmsList(updated);
    await AlarmStorage.scheduleNativeAlarm(updatedItem);
  }

  Future<void> _deleteAlarm(AlarmItem item) async {
    final updated = _alarms.where((a) => a.id != item.id).toList();
    setState(() => _alarms = updated);
    await AlarmStorage.saveAlarmsList(updated);
    await AlarmStorage.cancelNativeAlarm(item.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${twoDigits(item.hour)}:${twoDigits(item.minute)} budilnik o\'chirildi'),
        action: SnackBarAction(
          label: 'Qaytarish',
          textColor: AppColors.accentGold,
          onPressed: () async {
            final restored = [..._alarms, item]
              ..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
            await AlarmStorage.saveAlarmsList(restored);
            await AlarmStorage.scheduleNativeAlarm(item);
            await _loadData();
          },
        ),
      ),
    );
  }

  AlarmItem? get _nextEnabledAlarm {
    final enabled = _alarms.where((a) => a.enabled).toList();
    if (enabled.isEmpty) return null;
    enabled.sort((a, b) => a.nextTriggerDateTime().compareTo(b.nextTriggerDateTime()));
    return enabled.first;
  }

  String _nextAlarmSummary(AlarmItem next) {
    final diff = next.nextTriggerDateTime().difference(DateTime.now());
    final mins = (diff.inSeconds / 60).ceil().clamp(1, 10080);
    final days = mins ~/ (60 * 24);
    final hours = (mins % (60 * 24)) ~/ 60;
    final remMins = mins % 60;
    if (days > 0) return '$days kun $hours soat $remMins daq qoldi';
    if (hours > 0) return '$hours soat $remMins daqiqadan keyin';
    return '$remMins daqiqadan keyin';
  }

  @override
  void dispose() {
    _ringSub?.cancel();
    super.dispose();
  }

  Widget _buildAlarmsTab() {
    final next = _nextEnabledAlarm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset('assets/icon.png', width: 46, height: 46),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aqlli Budilnik',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'AI harakat bilan uyg\'oning',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (_stats.streakDays > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_fire_department, color: AppColors.accentGold, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '${_stats.streakDays} kun',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_permissionsMissing)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Kamera yoki bildirishnoma ruxsati berilmagan',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: _requestPermissions,
                  child: const Text('Ruxsat berish'),
                ),
              ],
            ),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.surface,
                AppColors.surfaceLight.withValues(alpha: 0.85),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(
                next != null ? Icons.alarm_on : Icons.bedtime_outlined,
                color: next != null ? AppColors.accentGold : AppColors.textSecondary,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next != null
                          ? 'Keyingi budilnik · ${twoDigits(next.hour)}:${twoDigits(next.minute)}'
                          : 'Faol budilnik yo\'q',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      next != null
                          ? _nextAlarmSummary(next)
                          : 'Yangi budilnik qo\'shish uchun + tugmasini bosing',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: _alarms.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.alarm_add_outlined,
                        size: 64,
                        color: AppColors.textSecondary.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Hali budilnik qo\'shilmagan',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tongni tetik boshlash uchun birinchi budilnikni yarating',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _alarms.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final item = _alarms[idx];
                    return Dismissible(
                      key: ValueKey(item.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 22),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(Icons.delete_outline, color: Colors.white),
                      ),
                      onDismissed: (_) => _deleteAlarm(item),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => _openEditor(existing: item),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: item.enabled
                                ? AppColors.surface
                                : AppColors.surface.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: item.enabled
                                  ? AppColors.accent.withValues(alpha: 0.3)
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${twoDigits(item.hour)}:${twoDigits(item.minute)}',
                                          style: TextStyle(
                                            fontSize: 38,
                                            fontWeight: FontWeight.w300,
                                            color: item.enabled
                                                ? AppColors.textPrimary
                                                : AppColors.textSecondary,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        if (item.label.isNotEmpty) ...[
                                          const SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              item.label,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.accentGold,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        _chip(Icons.repeat, item.repeatSummary),
                                        _chip(
                                          item.mission.icon,
                                          item.mission == AlarmMission.none
                                              ? item.mission.title
                                              : '${item.mission.title} · ${item.difficulty.repsFor(item.mission)}x',
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: item.enabled,
                                activeThumbColor: AppColors.accentGold,
                                onChanged: (v) => _toggleAlarm(item, v),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: appBackground,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: SafeArea(
          child: IndexedStack(
            index: _tab,
            children: [
              _buildAlarmsTab(),
              ClockTab(
                isActive: _tab == 1,
                stats: _stats,
                onPracticeMission: () async {
                  await navKey.currentState?.push(
                    MaterialPageRoute(
                      builder: (_) => const MissionPage(alarmId: 0, previewMode: true),
                    ),
                  );
                },
              ),
              WorldTab(isActive: _tab == 2),
              TimerTab(isActive: _tab == 3),
            ],
          ),
        ),
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.alarm_add),
              label: const Text('Qo\'shish', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.alarm), label: 'Budilnik'),
          NavigationDestination(icon: Icon(Icons.access_time), label: 'Soat'),
          NavigationDestination(icon: Icon(Icons.public), label: 'Dunyo'),
          NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'Taymer'),
        ],
      ),
    );
  }
}
