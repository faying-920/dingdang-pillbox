import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../constants/time_slots.dart';
import '../models/medicine.dart';

/// 本地到点服药提醒服务。
///
/// 按药品选择的服用时段，在默认时间（早 8:00 / 午 12:00 / 晚 18:00 / 睡前 21:00）
/// 调度每日重复的系统通知。通知只在本机调度，不依赖云端服务。
class NotificationService {
  NotificationService._private();
  static final NotificationService instance = NotificationService._private();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'med_reminder';
  static const _channelName = '服药提醒';
  static const _channelDesc = '到点提醒服用当前药品';

  bool _initialized = false;

  /// 初始化插件、时区并申请通知权限。重复调用安全。
  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    // 项目面向国内用户，统一按东八区调度。
    tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));

    const androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: initSettings);

    // Android 13+ 通知权限
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();

    _initialized = true;
  }

  /// 计算今天（或明天）下一个指定时刻。
  tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  /// 通知 id：药品 id * 100 + 时段序号，便于按药品整体取消。
  int _notifyId(int medicineId, String slot) =>
      medicineId * 100 + TimeSlots.all.indexOf(slot);

  /// 取消某药品的全部提醒通知。
  Future<void> cancelMedicine(int medicineId) async {
    for (final slot in TimeSlots.all) {
      await _plugin.cancel(id: _notifyId(medicineId, slot));
    }
  }

  /// 为一种药按所选时段重建每日提醒；先清掉旧通知再安排新的。
  Future<void> scheduleMedicine(Medicine medicine, List<String> slots) async {
    await init();
    await cancelMedicine(medicine.id ?? 0);

    for (final slot in slots) {
      final timeText = TimeSlots.defaultTimes[slot] ?? '08:00';
      final parts = timeText.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = int.tryParse(parts[1]) ?? 0;

      final dosePart = medicine.dose.isEmpty ? '' : '，${medicine.dose}';
      final body =
          '小白提醒你：该吃 ${medicine.name}$dosePart（${TimeSlots.labelOf(slot)}）了';

      await _plugin.zonedSchedule(
        id: _notifyId(medicine.id ?? 0, slot),
        title: '该吃药了',
        body: body,
        scheduledDate: _nextInstanceOf(hour, minute),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  /// 全量重建：录入/修改/删除后，按当前数据库里的药品和计划刷新一遍通知。
  Future<void> rescheduleAll(
      List<Medicine> medicines, Map<int, List<String>> slotsByMedicineId) async {
    await init();
    await _plugin.cancelAll();
    for (final m in medicines) {
      final slots = slotsByMedicineId[m.id] ?? const [];
      if (m.id != null && slots.isNotEmpty) {
        await scheduleMedicine(m, slots);
      }
    }
  }
}
