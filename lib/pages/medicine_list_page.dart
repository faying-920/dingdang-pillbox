import 'package:flutter/material.dart';

import '../character.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../services/notification_service.dart';
import '../services/preference_service.dart';
import '../widgets/app_background.dart';
import 'medicine_edit_page.dart';

/// 药品列表主页：展示已录入的全部药品，支持新增、编辑、删除。
class MedicineListPage extends StatefulWidget {
  const MedicineListPage({super.key});

  @override
  State<MedicineListPage> createState() => _MedicineListPageState();
}

class _MedicineListPageState extends State<MedicineListPage> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  List<Medicine> _medicines = [];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _db.getAllMedicines();
      if (mounted) {
        setState(() {
          _medicines = list;
          _loading = false;
          _error = false;
        });
      }
    } catch (e) {
      // 数据库读取失败：进入错误态，允许重试，不让页面白屏崩溃
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  Future<void> _openEditPage({Medicine? medicine}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MedicineEditPage(medicine: medicine),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _confirmDelete(Medicine medicine) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除药品'),
        content: Text('确定要删除「${medicine.name}」吗？此操作不能撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await _db.deleteMedicine(medicine.id!);
        // 取消该药的本机提醒通知，失败不阻断删除。
        try {
          await NotificationService.instance.cancelMedicine(medicine.id!);
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('已删除「${medicine.name}」')));
          _load();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(Character.deleteFailed)));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('叮当药匣 · 我的药品'),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: PreferenceService.instance.largeFont,
            builder: (context, large, _) => IconButton(
              icon: Icon(large ? Icons.text_decrease : Icons.text_increase),
              tooltip: large ? '退出大字模式' : '大字模式',
              onPressed: () =>
                  PreferenceService.instance.setLargeFont(!large),
            ),
          ),
        ],
      ),
      body: AppBackground(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error
                ? _buildErrorState()
                : _medicines.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _medicines.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _buildMedicineCard(_medicines[index]),
                  ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditPage(),
        icon: const Icon(Icons.add),
        label: const Text('添加药品'),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.grey),
          const SizedBox(height: 16),
          Text(Character.loadFailed,
              style: TextStyle(fontSize: 16, color: Colors.grey[700])),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _load,
            child: Text(Character.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/images/xiaobai.png', height: 140),
          const SizedBox(height: 16),
          Text(Character.emptyMedicineTitle,
              style: TextStyle(fontSize: 18, color: Colors.grey[700])),
          const SizedBox(height: 8),
          Text(Character.emptyMedicineSubtitle,
              style: const TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => _openEditPage(),
            child: const Text('添加第一种药'),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicineCard(Medicine m) {
    final subtitleParts = <String>[
      if (m.dosageForm.isNotEmpty) m.dosageForm,
      if (m.spec.isNotEmpty) m.spec,
    ];
    final planParts = <String>[
      if (m.dose.isNotEmpty) m.dose,
      if (m.frequency.isNotEmpty) m.frequency,
    ];

    return Card(
      elevation: 1.5,
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.medication),
        ),
        title: Text(m.name,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.genericName.isNotEmpty) Text('通用名：${m.genericName}'),
            if (subtitleParts.isNotEmpty) Text(subtitleParts.join(' · ')),
            if (planParts.isNotEmpty) Text(planParts.join('，')),
            Text(
              [
                if (m.stock != null) '剩余 ${m.stock} 份',
                if (m.expiryDate.isNotEmpty) '有效期至 ${m.expiryDate}',
              ].join('　'),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: '编辑',
              onPressed: () => _openEditPage(medicine: m),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: '删除',
              onPressed: () => _confirmDelete(m),
            ),
          ],
        ),
        onTap: () => _openEditPage(medicine: m),
      ),
    );
  }
}
