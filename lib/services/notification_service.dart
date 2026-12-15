import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../constants/time_slots.dart';
import '../models/medicine.dart';
import '../models/schedule.dart';

/// 本地到点服药提醒服务（闹钟式）。
///
/// 按每条计划设置的具体时间（HH:mm）调度每日重复的系统通知，
/// 到点播放提示音并震动，像闹钟一样提醒老人吃药。
/// 通知只在本机调度，不依赖云端服务。
class NotificationService {
  NotificationService._private();
  static final NotificationService instance = NotificationService._private();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'med_reminder';
  static const _channelName = '服药提醒';
  static const _channelDesc = '到点响铃震动，提醒服用当前药品';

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
    // Android 12+ 精确闹钟权限（到点提醒依赖）
    try {
      await android?.requestExactAlarmsPermission();
    } catch (_) {}

    _initialized = true;
  }

  /// 解析 HH:mm，非法时回退到指定时段的默认时间。
  static (int, int) _parseTime(String? timeText, String slot) {
    final fallback = TimeSlots.timeOf(slot);
    final text = (timeText == null || timeText.isEmpty) ? fallback : timeText;
    final parts = text.split(':');
    final hour = int.tryParse(parts[0]) ?? 8;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return (hour.clamp(0, 23), minute.clamp(0, 59));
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

  /// 统一的通知渠道配置：最高优先级、响铃、震动，按闹钟类别对待。
  NotificationDetails _details() => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          playSound: true,
          enableVibration: true,
          autoCancel: true,
          vibrationPattern: Int64List.fromList([0, 600, 200, 600]),
        ),
      );

  /// 取消某药品的全部提醒通知。
  Future<void> cancelMedicine(int medicineId) async {
    for (final slot in TimeSlots.all) {
      await _plugin.cancel(id: _notifyId(medicineId, slot));
    }
  }

  /// 为一种药按所选计划（时段 + 具体时分）重建每日提醒；先清旧通知再安排新的。
  Future<void> scheduleMedicine(
      Medicine medicine, List<Schedule> entries) async {
    await init();
    await cancelMedicine(medicine.id ?? 0);

    for (final entry in entries) {
      final (hour, minute) = _parseTime(entry.timeText, entry.timeSlot);
      final dosePart = medicine.dose.isEmpty ? '' : '，${medicine.dose}';
      final body =
          '该吃 ${medicine.name}$dosePart（${TimeSlots.labelOf(entry.timeSlot)} ${entry.timeText}）了';

      await _plugin.zonedSchedule(
        id: _notifyId(medicine.id ?? 0, entry.timeSlot),
        title: '该吃药了',
        body: body,
        scheduledDate: _nextInstanceOf(hour, minute),
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  /// 全量重建：录入/修改/删除后，按当前数据库里的药品和计划刷新一遍通知。
  Future<void> rescheduleAll(
      List<Medicine> medicines, Map<int, List<Schedule>> entriesByMedicineId) async {
    await init();
    await _plugin.cancelAll();
    for (final m in medicines) {
      final entries = entriesByMedicineId[m.id] ?? const [];
      if (m.id != null && entries.isNotEmpty) {
        await scheduleMedicine(m, entries);
      }
    }
  }
}
