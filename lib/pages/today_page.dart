import 'package:flutter/material.dart';

import '../character.dart';
import '../constants/time_slots.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../services/preference_service.dart';
import '../widgets/app_background.dart';

/// 今日页的一条待办：某种药在某个时段、具体时间
class _TodayItem {
  final Medicine medicine;
  final String slot;
  final String timeText;
  final bool taken;

  const _TodayItem({
    required this.medicine,
    required this.slot,
    required this.timeText,
    required this.taken,
  });
}

/// 今日服药页：按一天中的时段列出待服药，支持打卡记录。
class TodayPage extends StatefulWidget {
  const TodayPage({super.key});

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with WidgetsBindingObserver {
  final DatabaseHelper _db = DatabaseHelper.instance;
  List<_TodayItem> _items = [];
  bool _loading = true;
  bool _error = false;
  String _loadedDate = '';

  String get _todayKey {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 回到前台时检查日期：跨天后重新加载，避免继续显示前一天的打卡状态。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _todayKey != _loadedDate) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final medicines = await _db.getAllMedicines();
      final schedules = await _db.getAllSchedules();
      final records = await _db.getRecordsForDate(_todayKey);

      final medById = {for (final m in medicines) m.id!: m};
      final takenKeys = {
        for (final r in records) '${r.medicineId}-${r.timeSlot}'
      };

      final items = <_TodayItem>[];
      for (final s in schedules) {
        final med = medById[s.medicineId];
        if (med == null) continue;
        final taken = takenKeys.contains('${s.medicineId}-${s.timeSlot}');
        items.add(_TodayItem(
          medicine: med,
          slot: s.timeSlot,
          timeText: s.timeText.isEmpty ? TimeSlots.timeOf(s.timeSlot) : s.timeText,
          taken: taken,
        ));
      }

      items.sort((a, b) {
        final bySlot = TimeSlots.orderOf(a.slot).compareTo(TimeSlots.orderOf(b.slot));
        return bySlot != 0 ? bySlot : a.timeText.compareTo(b.timeText);
      });

      if (mounted) {
        setState(() {
          _items = items;
          _loadedDate = _todayKey;
          _loading = false;
          _error = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  Future<void> _markTaken(_TodayItem item) async {
    try {
      await _db.markTaken(item.medicine.id!, item.slot, _todayKey);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(Character.takenSuccess)));
      }
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(Character.markFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final takenCount = _items.where((e) => e.taken).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('今日服药'),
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
                : _items.isEmpty
                    ? _buildEmptyState()
                    : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildHeader(takenCount),
                      const SizedBox(height: 16),
                      ..._items.map(_buildItemCard),
                    ],
                  ),
      ),
    );
  }

  Widget _buildHeader(int takenCount) {
    final hour = DateTime.now().hour;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Image.asset('assets/images/xiaobai.png', height: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Character.greeting(hour)}，我是小白',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  Character.progress(takenCount, _items.length),
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ],
            ),
          ),
        ],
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
          Text(Character.todayEmptyTitle,
              style: TextStyle(fontSize: 18, color: Colors.grey[700])),
          const SizedBox(height: 8),
          Text(Character.todayEmptySubtitle,
              style: const TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildItemCard(_TodayItem item) {
    final med = item.medicine;
    final dosePart = med.dose.isEmpty ? '' : '，${med.dose}';
    final remind = Character.remindMedicine(med.name, med.dose);

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const CircleAvatar(
              child: Icon(Icons.medication),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(med.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(
                    '${TimeSlots.labelOf(item.slot)} · ${item.timeText}$dosePart',
                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(remind,
                      style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                  if (med.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.medical_information_outlined,
                            size: 14, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            med.note,
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            item.taken
                ? Column(
                    children: [
                      const Icon(Icons.check_circle,
                          color: Colors.green, size: 28),
                      const SizedBox(height: 4),
                      Text(Character.takenLabel,
                          style: const TextStyle(
                              color: Colors.green, fontSize: 12)),
                    ],
                  )
                : ElevatedButton(
                    onPressed: () => _markTaken(item),
                    child: Text(Character.takenButton),
                  ),
          ],
        ),
      ),
    );
  }
}
