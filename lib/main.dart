import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'squat_page.dart';

final navKey = GlobalKey<NavigatorState>();

const background = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF251B5C), Color(0xFF6B3FA0), Color(0xFFFF9F5A)],
  ),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Alarm.init();
  runApp(MaterialApp(
    navigatorKey: navKey,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.orange, brightness: Brightness.dark),
    home: const HomePage(),
  ));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime? time;
  bool open = false;

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    await [
      Permission.camera,
      Permission.notification,
      Permission.scheduleExactAlarm,
      Permission.systemAlertWindow,
    ].request();
    Alarm.ringing.listen((set) async {
      if (open || set.alarms.isEmpty) return;
      open = true;
      await navKey.currentState!.push(MaterialPageRoute(
        builder: (_) => SquatPage(id: set.alarms.first.id),
      ));
      open = false;
      load();
    });
    load();
  }

  Future<void> load() async {
    final list = await Alarm.getAlarms();
    if (!mounted) return;
    setState(() => time = list.isEmpty ? null : list.first.dateTime);
  }

  Future<void> save(DateTime date) async {
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: 1,
        dateTime: date,
        assetAudioPath: null,
        loopAudio: true,
        vibrate: true,
        androidFullScreenIntent: true,
        androidStopAlarmOnTermination: false,
        volumeSettings: const VolumeSettings.fixed(volume: 1, volumeEnforced: true),
        notificationSettings: const NotificationSettings(
          title: 'Uyg\'oning!',
          body: 'Mashqni bajaring',
        ),
      ),
    );
    load();
  }

  Future<void> pick() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (t == null) return;
    final now = DateTime.now();
    var date = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    if (!date.isAfter(now)) {
      date = DateTime(now.year, now.month, now.day + 1, t.hour, t.minute);
    }
    save(date);
  }

  @override
  Widget build(BuildContext context) {
    final t = time;
    return Scaffold(
      body: Container(
        decoration: background,
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        child: SafeArea(
          child: Column(
            children: [
              Image.asset('assets/icon.png', width: 110),
              const SizedBox(height: 12),
              const Text('Aqlli budilnik', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
              const Spacer(),
              Card(
                color: Colors.white12,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        Text(
                          t == null ? '--:--' : TimeOfDay.fromDateTime(t).format(context),
                          style: const TextStyle(fontSize: 76, fontWeight: FontWeight.w200),
                        ),
                        Text(t == null ? 'Budilnik o\'chiq' : 'Budilnik yoqilgan'),
                        if (t != null)
                          TextButton(
                            onPressed: () async {
                              await Alarm.stop(1);
                              load();
                            },
                            child: const Text('O\'chirish'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: pick,
                icon: const Icon(Icons.alarm_add),
                label: const Text('Vaqt qo\'yish'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
              ),
              TextButton(
                onPressed: () => save(DateTime.now().add(const Duration(seconds: 15))),
                child: const Text('Sinab ko\'rish (15 soniya)', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
