/// 服药打卡记录：某一天某一种药某个时段是否已服用。
class Record {
  final int? id;
  final int medicineId;
  final String timeSlot;
  final String planDate; // yyyy-MM-dd
  final String? takenAt; // 打卡时间 ISO；未打卡为 null
  final String status; // taken 已吃 / pending 待吃

  const Record({
    this.id,
    required this.medicineId,
    required this.timeSlot,
    required this.planDate,
    this.takenAt,
    this.status = 'pending',
  });

  bool get isTaken => status == 'taken';

  factory Record.fromMap(Map<String, dynamic> map) {
    return Record(
      id: map['id'] as int?,
      medicineId: map['medicine_id'] as int,
      timeSlot: map['time_slot'] as String? ?? '',
      planDate: map['plan_date'] as String? ?? '',
      takenAt: map['taken_at'] as String?,
      status: map['status'] as String? ?? 'pending',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicine_id': medicineId,
      'time_slot': timeSlot,
      'plan_date': planDate,
      'taken_at': takenAt,
      'status': status,
    };
  }
}
