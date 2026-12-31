import 'package:flutter/material.dart';
import '../models/alarm_item.dart';
import '../theme/app_theme.dart';

class AlarmEditorSheet extends StatefulWidget {
  const AlarmEditorSheet({super.key, this.existing, required this.newId});

  final AlarmItem? existing;
  final int newId;

  @override
  State<AlarmEditorSheet> createState() => _AlarmEditorSheetState();
}

class _AlarmEditorSheetState extends State<AlarmEditorSheet> {
  late int _hour;
  late int _minute;
  late TextEditingController _labelCtrl;
  late List<int> _repeatDays;
  late AlarmMission _mission;
  late MissionDifficulty _difficulty;
  late bool _vibrate;
  late bool _fadeIn;
  late int _snoozeMinutes;

  static const _quickLabels = ['Ishga', 'Sport', 'Dars', 'Bomdod', 'Uchrashuv'];
  static const _dayNames = [
    (1, 'Du'),
    (2, 'Se'),
    (3, 'Ch'),
    (4, 'Pa'),
    (5, 'Ju'),
    (6, 'Sh'),
    (7, 'Ya'),
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final now = DateTime.now();
    _hour = e?.hour ?? now.hour;
    _minute = e?.minute ?? ((now.minute + 1) % 60);
    _labelCtrl = TextEditingController(text: e?.label ?? '');
    _repeatDays = [...(e?.repeatDays ?? const <int>[])];
    _mission = e?.mission ?? AlarmMission.random;
    _difficulty = e?.difficulty ?? MissionDifficulty.medium;
    _vibrate = e?.vibrate ?? true;
    _fadeIn = e?.fadeIn ?? true;
    _snoozeMinutes = e?.snoozeMinutes ?? 5;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  AlarmItem _buildPreviewItem() => AlarmItem(
        id: widget.existing?.id ?? widget.newId,
        hour: _hour,
        minute: _minute,
        enabled: true,
        label: _labelCtrl.text.trim(),
        repeatDays: _repeatDays,
        mission: _mission,
        difficulty: _difficulty,
        vibrate: _vibrate,
        fadeIn: _fadeIn,
        snoozeMinutes: _snoozeMinutes,
      );

  Widget _wheel(int count, int value, ValueChanged<int> onChanged) {
    return SizedBox(
      width: 92,
      height: 170,
      child: ListWheelScrollView.useDelegate(
        controller: FixedExtentScrollController(initialItem: value),
        itemExtent: 56,
        diameterRatio: 1.4,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) => setState(() => onChanged(i % count)),
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var i = 0; i < count; i++)
              Center(
                child: Text(
                  twoDigits(i),
                  style: TextStyle(
                    fontSize: i == value ? 42 : 28,
                    fontWeight: i == value ? FontWeight.w600 : FontWeight.w300,
                    color: i == value ? AppColors.accentGold : Colors.white24,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = _buildPreviewItem();
    final diff = preview.nextTriggerDateTime().difference(DateTime.now());
    final totalMinutes = (diff.inSeconds / 60).ceil().clamp(1, 10080);
    final days = totalMinutes ~/ (60 * 24);
    final hours = (totalMinutes % (60 * 24)) ~/ 60;
    final mins = totalMinutes % 60;
    final countdownText = days > 0
        ? '$days kun $hours soat $mins daqiqadan keyin'
        : '$hours soat $mins daqiqadan keyin';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgMid,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existing == null ? 'Yangi budilnik' : 'Budilnikni tahrirlash',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                Text(
                  countdownText,
                  style: const TextStyle(fontSize: 12, color: AppColors.accentGold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _wheel(24, _hour, (v) => _hour = v),
                  const Text(':', style: TextStyle(fontSize: 38, color: AppColors.accentGold)),
                  _wheel(60, _minute, (v) => _minute = v),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _labelCtrl,
              decoration: InputDecoration(
                hintText: 'Nomi (masalan: Ishga, Sport)',
                prefixIcon: const Icon(Icons.label_outline, color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final q in _quickLabels)
                  ActionChip(
                    label: Text(q, style: const TextStyle(fontSize: 12)),
                    backgroundColor: AppColors.surfaceLight,
                    side: BorderSide.none,
                    onPressed: () => setState(() => _labelCtrl.text = q),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Takrorlash', style: TextStyle(fontWeight: FontWeight.w600)),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _repeatDays = [1, 2, 3, 4, 5]),
                      child: const Text('Ish kunlari', style: TextStyle(fontSize: 12)),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _repeatDays = [1, 2, 3, 4, 5, 6, 7]),
                      child: const Text('Har kuni', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (dayNum, name) in _dayNames)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        if (_repeatDays.contains(dayNum)) {
                          _repeatDays.remove(dayNum);
                        } else {
                          _repeatDays.add(dayNum);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _repeatDays.contains(dayNum)
                            ? AppColors.accent
                            : AppColors.surface,
                        border: Border.all(
                          color: _repeatDays.contains(dayNum)
                              ? AppColors.accent
                              : AppColors.border,
                        ),
                      ),
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _repeatDays.contains(dayNum)
                              ? Colors.black
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Uyg\'otuvchi mashq', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SizedBox(
              height: 86,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: AlarmMission.values.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final m = AlarmMission.values[idx];
                  final selected = m == _mission;
                  return GestureDetector(
                    onTap: () => setState(() => _mission = m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 112,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.accentSoft : AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? AppColors.accent : AppColors.border,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            m.icon,
                            color: selected ? AppColors.accentGold : AppColors.textSecondary,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            m.title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_mission != AlarmMission.none) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Qiyinlik darajasi', style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '${_difficulty.repsFor(_mission)} marta',
                    style: const TextStyle(color: AppColors.accentGold, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<MissionDifficulty>(
                segments: [
                  for (final d in MissionDifficulty.values)
                    ButtonSegment(value: d, label: Text(d.label)),
                ],
                selected: {_difficulty},
                onSelectionChanged: (s) => setState(() => _difficulty = s.first),
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Yumshoq ovoz (Fade-in)'),
              subtitle: const Text('Ovoz asta-sekin balandlashadi', style: TextStyle(fontSize: 12)),
              value: _fadeIn,
              onChanged: (v) => setState(() => _fadeIn = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tebranish (Vibratsiya)'),
              value: _vibrate,
              onChanged: (v) => setState(() => _vibrate = v),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Kechiktirish (Snooze)', style: TextStyle(fontWeight: FontWeight.w600)),
                DropdownButton<int>(
                  value: _snoozeMinutes,
                  dropdownColor: AppColors.surfaceLight,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('O\'chirilgan')),
                    DropdownMenuItem(value: 5, child: Text('5 daqiqa')),
                    DropdownMenuItem(value: 10, child: Text('10 daqiqa')),
                    DropdownMenuItem(value: 15, child: Text('15 daqiqa')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _snoozeMinutes = v);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, _buildPreviewItem()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text(
                  'Saqlash',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
