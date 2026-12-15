import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../character.dart';
import '../constants/time_slots.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../models/schedule.dart';
import '../services/medicine_advice_service.dart';
import '../services/medicine_recognition_service.dart';
import '../services/notification_service.dart';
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
  /// 已选时段 → 提醒时间 HH:mm
  final Map<String, String> _slotTimes = {};
  bool _recognizing = false;
  bool _advicing = false;
  String _advice = '';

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
    _advice = m?.advice ?? '';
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
      final schedules =
          await DatabaseHelper.instance.getSchedulesForMedicine(m!.id!);
      if (mounted) {
        setState(() {
          _slotTimes.addEntries(schedules.map((s) =>
              MapEntry(s.timeSlot, s.timeText.isEmpty ? TimeSlots.timeOf(s.timeSlot) : s.timeText)));
        });
      }
    } else {
      // 新增时默认选中早上 08:00
      if (mounted) {
        setState(() => _slotTimes[TimeSlots.morning] = TimeSlots.defaultTimes[TimeSlots.morning]!);
      }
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

  /// 基于当前表单信息，调用 AI 生成用药提示，结果暂存并随保存落库。
  Future<void> _generateAdvice() async {
    if (_advicing) return;
    final stock = int.tryParse(_stockCtrl.text.trim());
    final draft = Medicine(
      name: _nameCtrl.text.trim(),
      genericName: _genericCtrl.text.trim(),
      dosageForm: _dosageForm,
      spec: _specCtrl.text.trim(),
      dose: _doseCtrl.text.trim(),
      frequency: _frequency,
      stock: stock,
      note: _noteCtrl.text.trim(),
      createdAt: '',
    );

    setState(() => _advicing = true);
    try {
      final result =
          await MedicineAdviceService.instance.generate(draft);
      if (!mounted) return;
      setState(() => _advice = result);
    } on AdviceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('用药提示生成失败，请稍后再试')),
        );
      }
    } finally {
      if (mounted) setState(() => _advicing = false);
    }
  }

  /// 拍照或从相册选图后，调用视觉模型识别并回填表单。
  Future<void> _recognizeFrom(ImageSource source) async {
    if (_recognizing) return;

    final XFile? file;
    try {
      final picker = ImagePicker();
      file = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1200,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('无法打开相机或相册，请稍后再试')),
        );
      }
      return;
    }
    if (file == null) return;

    setState(() => _recognizing = true);
    try {
      final Uint8List bytes = await file.readAsBytes();
      final result = await MedicineRecognitionService.instance.recognize(bytes);
      if (!mounted) return;
      _fillRecognized(result);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(Character.recognizeResult)),
      );
    } on RecognitionException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('识别失败，请手动填写')),
        );
      }
    } finally {
      if (mounted) setState(() => _recognizing = false);
    }
  }

  /// 把识别结果回填到表单；只覆盖非空字段，剂型/频次归一化到下拉可选值。
  void _fillRecognized(RecognizedMedicine r) {
    if (r.name.isNotEmpty) _nameCtrl.text = r.name;
    if (r.genericName.isNotEmpty) _genericCtrl.text = r.genericName;
    if (r.spec.isNotEmpty) _specCtrl.text = r.spec;
    if (r.dose.isNotEmpty) _doseCtrl.text = r.dose;
    if (r.note.isNotEmpty) _noteCtrl.text = r.note;
    if (r.dosageForm.isNotEmpty) {
      _dosageForm =
          _dosageForms.contains(r.dosageForm) ? r.dosageForm : '其他';
    }
    if (r.frequency.isNotEmpty && _frequencies.contains(r.frequency)) {
      _frequency = r.frequency;
    }
    setState(() {});
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_slotTimes.isEmpty) {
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
      advice: _advice.trim(),
      createdAt: widget.medicine?.createdAt ?? DateTime.now().toIso8601String(),
    );

    final entries = _slotTimes.entries
        .map((e) => Schedule(medicineId: 0, timeSlot: e.key, timeText: e.value))
        .toList();

    try {
      final db = DatabaseHelper.instance;
      final int mid;
      if (_isEditing) {
        await db.updateMedicine(medicine);
        mid = medicine.id!;
      } else {
        mid = await db.insertMedicine(medicine);
      }

      await db.replaceSchedules(mid, entries);

      // 按新计划重建本机到点提醒；通知失败不阻断药品保存。
      try {
        final saved = medicine.copyWith(id: mid);
        await NotificationService.instance.scheduleMedicine(saved, entries);
      } catch (_) {}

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
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.photo_camera_outlined,
                        color: Color(0xFF5B8DD9)),
                    const SizedBox(width: 8),
                    Text('AI 拍照识别',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[800])),
                  ]),
                  const SizedBox(height: 10),
                  if (_recognizing)
                    Row(children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(Character.recognizeProcessing,
                          style: TextStyle(color: Colors.grey[600])),
                    ])
                  else
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _recognizeFrom(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text(Character.recognizeCamera),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _recognizeFrom(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text(Character.recognizeAlbum),
                        ),
                      ),
                    ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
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
                  initialValue: _dosageForm,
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
                  initialValue: _frequency,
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
            ...TimeSlots.all.map((slot) {
              final selected = _slotTimes.containsKey(slot);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(TimeSlots.labelOf(slot)),
                      selected: selected,
                      onSelected: (v) => setState(() {
                        if (v) {
                          _slotTimes[slot] = TimeSlots.timeOf(slot);
                        } else {
                          _slotTimes.remove(slot);
                        }
                      }),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      selected ? TimeSlots.timeOf(slot) : '未选择',
                      style: TextStyle(
                          color: selected ? Colors.grey[700] : Colors.grey[400]),
                    ),
                  ],
                ),
              );
            }),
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
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.auto_awesome_outlined,
                        color: Color(0xFF5B8DD9)),
                    const SizedBox(width: 8),
                    Text('AI 用药提示',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[800])),
                  ]),
                  const SizedBox(height: 10),
                  if (_advicing)
                    Row(children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text('小白正在整理用药提示…',
                          style: TextStyle(color: Colors.grey[600])),
                    ])
                  else if (_advice.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F6FC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_advice,
                          style: const TextStyle(
                              height: 1.5, fontSize: 14)),
                    )
                  else
                    Text('根据药品信息生成注意事项与风险提醒，仅供参考。',
                        style: TextStyle(color: Colors.grey[600])),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _advicing ? null : _generateAdvice,
                    icon: Icon(_advice.isEmpty
                        ? Icons.auto_awesome_outlined
                        : Icons.refresh),
                    label: Text(_advice.isEmpty ? '生成用药提示' : '重新生成'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '医嘱 / 注意事项',
                hintText: '饭前或饭后、禁忌、需要错开服用等（选填）',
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
