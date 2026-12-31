import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';

class TimerTab extends StatefulWidget {
  const TimerTab({super.key, required this.isActive});

  final bool isActive;

  @override
  State<TimerTab> createState() => _TimerTabState();
}

class _TimerTabState extends State<TimerTab> {
  int _mode = 0; // 0 = Sekundomer, 1 = Taymer

  // Stopwatch state
  final _watch = Stopwatch();
  final _laps = <String>[];
  Timer? _swTimer;

  // Countdown timer state
  int _selectedSeconds = 300; // 5 min default
  int _remainingSeconds = 300;
  bool _countdownRunning = false;
  Timer? _cdTimer;

  @override
  void dispose() {
    _swTimer?.cancel();
    _cdTimer?.cancel();
    super.dispose();
  }

  void _toggleStopwatch() {
    if (_watch.isRunning) {
      _watch.stop();
      _swTimer?.cancel();
    } else {
      _watch.start();
      _swTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (mounted) setState(() {});
      });
    }
    setState(() {});
  }

  void _lapOrResetStopwatch() {
    setState(() {
      if (_watch.isRunning) {
        _laps.insert(0, _formattedStopwatch);
      } else {
        _watch.reset();
        _laps.clear();
      }
    });
  }

  String get _formattedStopwatch {
    final t = _watch.elapsed;
    return '${twoDigits(t.inMinutes)}:${twoDigits(t.inSeconds % 60)}.${twoDigits(t.inMilliseconds % 1000 ~/ 10)}';
  }

  void _setCountdownPreset(int seconds) {
    _cdTimer?.cancel();
    setState(() {
      _countdownRunning = false;
      _selectedSeconds = seconds;
      _remainingSeconds = seconds;
    });
  }

  void _toggleCountdown() {
    if (_countdownRunning) {
      _cdTimer?.cancel();
      setState(() => _countdownRunning = false);
      return;
    }
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _selectedSeconds;
    }
    setState(() => _countdownRunning = true);
    _cdTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        timer.cancel();
        HapticFeedback.heavyImpact();
        setState(() {
          _remainingSeconds = 0;
          _countdownRunning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Taymer vaqti tugadi!')),
        );
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, icon: Icon(Icons.timer_outlined), label: Text('Sekundomer')),
            ButtonSegment(value: 1, icon: Icon(Icons.hourglass_bottom), label: Text('Taymer')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _mode == 0 ? _buildStopwatch() : _buildCountdown(),
        ),
      ],
    );
  }

  Widget _buildStopwatch() {
    return Column(
      children: [
        const SizedBox(height: 20),
        Text(
          _formattedStopwatch,
          style: const TextStyle(
            fontSize: 58,
            fontWeight: FontWeight.w200,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _lapOrResetStopwatch,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Text(_watch.isRunning ? 'Aylana' : 'Tozalash'),
            ),
            const SizedBox(width: 16),
            FilledButton(
              onPressed: _toggleStopwatch,
              style: FilledButton.styleFrom(
                backgroundColor: _watch.isRunning ? AppColors.danger : AppColors.accent,
                foregroundColor: _watch.isRunning ? Colors.white : Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              child: Text(_watch.isRunning ? 'To\'xtatish' : 'Boshlash'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListView.separated(
            itemCount: _laps.length,
            separatorBuilder: (_, __) => const Divider(color: AppColors.border, height: 1),
            itemBuilder: (_, i) => ListTile(
              title: Text(
                '${_laps.length - i}-aylana',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              trailing: Text(
                _laps[i],
                style: const TextStyle(
                  fontSize: 18,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCountdown() {
    final progress = _selectedSeconds == 0 ? 0.0 : _remainingSeconds / _selectedSeconds;
    final mins = _remainingSeconds ~/ 60;
    final secs = _remainingSeconds % 60;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 210,
          height: 210,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: progress,
                strokeWidth: 10,
                backgroundColor: AppColors.surfaceLight,
                valueColor: const AlwaysStoppedAnimation(AppColors.accent),
              ),
              Center(
                child: Text(
                  '${twoDigits(mins)}:${twoDigits(secs)}',
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w300,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          children: [
            for (final (label, sec) in [
              ('1 daq', 60),
              ('5 daq', 300),
              ('15 daq', 900),
              ('25 daq', 1500),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _selectedSeconds == sec,
                onSelected: (_) => _setCountdownPreset(sec),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: () => _setCountdownPreset(_selectedSeconds),
              child: const Text('Qayta'),
            ),
            const SizedBox(width: 16),
            FilledButton(
              onPressed: _toggleCountdown,
              style: FilledButton.styleFrom(
                backgroundColor: _countdownRunning ? AppColors.danger : AppColors.accent,
                foregroundColor: _countdownRunning ? Colors.white : Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              child: Text(_countdownRunning ? 'Pauza' : 'Boshlash'),
            ),
          ],
        ),
      ],
    );
  }
}
