/// 药品数据模型：对应本地数据库 medicines 表
class Medicine {
  final int? id;
  final String name; // 药品名称（商品名）
  final String genericName; // 通用名
  final String dosageForm; // 剂型：片剂 / 胶囊 / 颗粒 ...
  final String spec; // 规格，如 0.25g
  final String dose; // 单次剂量，如 1 片
  final String frequency; // 用药频次，如 每日2次
  final int? stock; // 剩余数量
  final String expiryDate; // 有效期 yyyy-MM-dd
  final String note; // 备注
  final String advice; // AI 生成的用药提示（注意事项/禁忌/风险），落库保存
  final String createdAt; // 录入时间

  const Medicine({
    this.id,
    required this.name,
    this.genericName = '',
    this.dosageForm = '',
    this.spec = '',
    this.dose = '',
    this.frequency = '',
    this.stock,
    this.expiryDate = '',
    this.note = '',
    this.advice = '',
    required this.createdAt,
  });

  /// 从数据库查询结果转成对象
  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      genericName: map['generic_name'] as String? ?? '',
      dosageForm: map['dosage_form'] as String? ?? '',
      spec: map['spec'] as String? ?? '',
      dose: map['dose'] as String? ?? '',
      frequency: map['frequency'] as String? ?? '',
      stock: map['stock'] as int?,
      expiryDate: map['expiry_date'] as String? ?? '',
      note: map['note'] as String? ?? '',
      advice: map['advice'] as String? ?? '',
      createdAt: map['created_at'] as String? ?? '',
    );
  }

  /// 写成数据库可存储的键值对
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'generic_name': genericName,
      'dosage_form': dosageForm,
      'spec': spec,
      'dose': dose,
      'frequency': frequency,
      'stock': stock,
      'expiry_date': expiryDate,
      'note': note,
      'advice': advice,
      'created_at': createdAt,
    };
  }

  /// 复制一份并替换部分字段（编辑时用）
  Medicine copyWith({
    int? id,
    String? name,
    String? genericName,
    String? dosageForm,
    String? spec,
    String? dose,
    String? frequency,
    int? stock,
    String? expiryDate,
    String? note,
    String? advice,
    String? createdAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      genericName: genericName ?? this.genericName,
      dosageForm: dosageForm ?? this.dosageForm,
      spec: spec ?? this.spec,
      dose: dose ?? this.dose,
      frequency: frequency ?? this.frequency,
      stock: stock ?? this.stock,
      expiryDate: expiryDate ?? this.expiryDate,
      note: note ?? this.note,
      advice: advice ?? this.advice,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
