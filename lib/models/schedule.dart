/// 用药计划：某一种药在某个时段、具体几点几分需要服用。
/// 一种药可对应多条计划（如每日 2 次 = 早上 08:00 + 晚上 18:00）。
class Schedule {
  final int? id;
  final int medicineId;
  final String timeSlot; // morning / noon / evening / bedtime
  final String timeText; // 提醒时间 HH:mm，精确到几点几分

  const Schedule({
    this.id,
    required this.medicineId,
    required this.timeSlot,
    this.timeText = '08:00',
  });

  factory Schedule.fromMap(Map<String, dynamic> map) {
    return Schedule(
      id: map['id'] as int?,
      medicineId: map['medicine_id'] as int,
      timeSlot: map['time_slot'] as String? ?? '',
      timeText: map['time_text'] as String? ?? '08:00',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicine_id': medicineId,
      'time_slot': timeSlot,
      'time_text': timeText,
    };
  }

  /// 复制一条计划，替换提醒时间。
  Schedule copyWith({String? timeText}) {
    return Schedule(
      id: id,
      medicineId: medicineId,
      timeSlot: timeSlot,
      timeText: timeText ?? this.timeText,
    );
  }
}
