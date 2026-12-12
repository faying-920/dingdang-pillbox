import 'package:flutter_test/flutter_test.dart';
import 'package:dingdang/models/medicine.dart';

void main() {
  test('药品模型 toMap / fromMap 往返一致', () {
    final m = Medicine(
      name: '布洛芬',
      dosageForm: '胶囊',
      frequency: '每日2次',
      createdAt: '2026-12-12T20:00:00.000',
    );
    final restored = Medicine.fromMap(m.toMap());

    expect(restored.name, '布洛芬');
    expect(restored.dosageForm, '胶囊');
    expect(restored.frequency, '每日2次');
    expect(restored.createdAt, '2026-12-12T20:00:00.000');
  });
}
