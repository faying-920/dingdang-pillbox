import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../character.dart';
import '../constants/time_slots.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../widgets/app_background.dart';

/// 新增 / 编辑药品的表单页。
/// 传入 [medicine] 即编辑，不传即新增。
class MedicineEditPage extends StatefulWidget {
  final Medicine? medicine;

  const MedicineEditPage({super.key, this.medicine});

  @override
  State<MedicineEditPage> createState() => _MedicineEditPageState();
}

class _MedicineEditPageState extends State<MedicineEditPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _genericCtrl;
  late final TextEditingController _specCtrl;
  late final TextEditingController _doseCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _noteCtrl;

  String _dosageForm = '片剂';
  String _frequency = '每日2次';
  String _expiryDate = '';
  final Set<String> _selectedSlots = {};

  static const _dosageForms = ['片剂', '胶囊', '颗粒', '口服液', '丸剂', '软膏', '其他'];
  static const _frequencies = ['每日1次', '每日2次', '每日3次', '每日4次', '隔日1次', '遵医嘱'];

  bool get _isEditing => widget.medicine != null;

  @override
  void initState() {
    super.initState();
    final m = widget.medicine;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _genericCtrl = TextEditingController(text: m?.genericName ?? '');
    _specCtrl = TextEditingController(text: m?.spec ?? '');
    _doseCtrl = TextEditingController(text: m?.dose ?? '');
    _stockCtrl = TextEditingController(text: m?.stock?.toString() ?? '');
    _noteCtrl = TextEditingController(text: m?.note ?? '');
    final df = m?.dosageForm ?? '';
    _dosageForm = df.isNotEmpty ? df : '片剂';
    final fr = m?.frequency ?? '';
    _frequency = fr.isNotEmpty ? fr : '每日2次';
    _expiryDate = m?.expiryDate ?? '';
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    final m = widget.medicine;
    if (m?.id != null) {
      final slots = await DatabaseHelper.instance.getSlotsForMedicine(m!.id!);
      if (mounted) setState(() => _selectedSlots.addAll(slots));
    } else {
      // 新增时默认选中早上
      if (mounted) setState(() => _selectedSlots.add(TimeSlots.morning));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _genericCtrl.dispose();
    _specCtrl.dispose();
    _doseCtrl.dispose();
    _stockCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      setState(() {
        _expiryDate =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSlots.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请至少选择一个服用时段')),
        );
      }
      return;
    }

    final stock = int.tryParse(_stockCtrl.text.trim());

    final medicine = Medicine(
      id: widget.medicine?.id,
      name: _nameCtrl.text.trim(),
      genericName: _genericCtrl.text.trim(),
      dosageForm: _dosageForm,
      spec: _specCtrl.text.trim(),
      dose: _doseCtrl.text.trim(),
      frequency: _frequency,
      stock: stock,
      expiryDate: _expiryDate,
      note: _noteCtrl.text.trim(),
      createdAt: widget.medicine?.createdAt ?? DateTime.now().toIso8601String(),
    );

    try {
      final db = DatabaseHelper.instance;
      final int mid;
      if (_isEditing) {
        await db.updateMedicine(medicine);
        mid = medicine.id!;
      } else {
        mid = await db.insertMedicine(medicine);
      }

      await db.replaceSchedules(mid, _selectedSlots.toList());

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(Character.saveFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑药品' : '添加药品'),
      ),
      body: AppBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: '药品名称 *',
                hintText: '如：布洛芬缓释胶囊',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? '请填写药品名称' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _genericCtrl,
              decoration: const InputDecoration(
                labelText: '通用名',
                hintText: '如：布洛芬',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _dosageForm,
                  decoration: const InputDecoration(
                    labelText: '剂型',
                    border: OutlineInputBorder(),
                  ),
                  items: _dosageForms
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _dosageForm = v ?? _dosageForm),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextFormField(
                  controller: _specCtrl,
                  decoration: const InputDecoration(
                    labelText: '规格',
                    hintText: '如 0.3g',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _doseCtrl,
                  decoration: const InputDecoration(
                    labelText: '单次剂量',
                    hintText: '如 1 片',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _frequency,
                  decoration: const InputDecoration(
                    labelText: '频次',
                    border: OutlineInputBorder(),
                  ),
                  items: _frequencies
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _frequency = v ?? _frequency),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('服用时段 *',
                  style: TextStyle(color: Colors.grey[700])),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: TimeSlots.all.map((slot) {
                final selected = _selectedSlots.contains(slot);
                return ChoiceChip(
                  label: Text(TimeSlots.labelOf(slot)),
                  selected: selected,
                  onSelected: (v) => setState(() {
                    if (v) {
                      _selectedSlots.add(slot);
                    } else {
                      _selectedSlots.remove(slot);
                    }
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _stockCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: '剩余数量',
                    hintText: '粒 / 片',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: InkWell(
                  onTap: _pickExpiryDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: '有效期',
                      border: OutlineInputBorder(),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_expiryDate.isEmpty ? '选择日期' : _expiryDate),
                        const Icon(Icons.calendar_today, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '备注',
                hintText: '饭后服用、医嘱提示等（选填）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_isEditing ? '保存修改' : '保存药品'),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
