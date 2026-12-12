/// 用药计划：某一种药在某个时段需要服用。
/// 一种药可对应多条计划（如每日2次 = 早上 + 晚上）。
class Schedule {
  final int? id;
  final int medicineId;
  final String timeSlot; // morning / noon / evening / bedtime

  const Schedule({
    this.id,
    required this.medicineId,
    required this.timeSlot,
  });

  factory Schedule.fromMap(Map<String, dynamic> map) {
    return Schedule(
      id: map['id'] as int?,
      medicineId: map['medicine_id'] as int,
      timeSlot: map['time_slot'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicine_id': medicineId,
      'time_slot': timeSlot,
    };
  }
}
