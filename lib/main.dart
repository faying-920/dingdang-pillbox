import 'package:flutter/material.dart';

import 'db/database.dart';
import 'models/schedule.dart';
import 'pages/main_shell.dart';
import 'services/notification_service.dart';
import 'services/preference_service.dart';

/// 启动时按数据库现有计划重建本机通知，避免新装/重启后提醒丢失。
Future<void> _rescheduleReminders() async {
  try {
    final db = DatabaseHelper.instance;
    final medicines = await db.getAllMedicines();
    final schedules = await db.getAllSchedules();
    final byMedicine = <int, List<Schedule>>{};
    for (final s in schedules) {
      byMedicine.putIfAbsent(s.medicineId, () => []).add(s);
    }
    await NotificationService.instance.rescheduleAll(medicines, byMedicine);
  } catch (_) {
    // 通知重建失败不影响应用启动。
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PreferenceService.instance.load();
  await NotificationService.instance.init();
  await _rescheduleReminders();
  runApp(const DingdangApp());
}

class DingdangApp extends StatelessWidget {
  const DingdangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '叮当药匣',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5B8DD9),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F4EE),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      // 监听大字模式开关，给整棵界面注入字号缩放比例。
      builder: (context, child) {
        return ValueListenableBuilder<bool>(
          valueListenable: PreferenceService.instance.largeFont,
          builder: (context, largeFont, _) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(
                  PreferenceService.instance.textScaleFactor,
                ),
              ),
              child: child!,
            );
          },
        );
      },
      home: const MainShell(),
    );
  }
}
