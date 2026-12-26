import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/time_slots.dart';
import '../db/database.dart';
import '../services/adherence_summary_service.dart';
import '../services/preference_service.dart';
import '../widgets/app_background.dart';

/// 依从率统计页：汇总近 7 天打卡情况，并调用 AI 生成服药小结。
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> with WidgetsBindingObserver {
  final DatabaseHelper _db = DatabaseHelper.instance;

  bool _loading = true;
  bool _error = false;
  bool _summarizing = false;

  int _expected = 0; // 近 7 天应服次数
  int _taken = 0; // 已服次数
  int _missed = 0; // 漏服次数
  double _rate = 0; // 依从率 0~1
  final List<String> _medicineNames = [];
  String _summary = '';

  List<String> _last7Days() {
    final now = DateTime.now();
    final keys = <String>[];
    String two(int n) => n.toString().padLeft(2, '0');
    for (int i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      keys.add('${d.year}-${two(d.month)}-${two(d.day)}');
    }
    return keys;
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

  /// 从后台回到前台时重新统计，避免跨天后仍显示前一天的结果。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final medicines = await _db.getAllMedicines();
      final schedules = await _db.getAllSchedules();
      final records = await _db.getAllRecords();
      final recent = _last7Days().toSet();

      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final todayKey = '${now.year}-${two(now.month)}-${two(now.day)}';
      final nowMin = now.hour * 60 + now.minute;

      int toMin(String timeText, String slot) {
        final t =
            timeText.trim().isNotEmpty ? timeText : TimeSlots.timeOf(slot);
        final p = t.split(':');
        if (p.length != 2) return 0;
        return (int.tryParse(p[0]) ?? 0) * 60 +
            (int.tryParse(p[1]) ?? 0);
      }

      // 今天只统计已到点（提醒时间不晚于当前时间）或已提前打卡的计划；
      // 未到点且未打卡的计划不计入应服/漏服。
      final takenRecords = records
          .where((r) => r.status == 'taken' && recent.contains(r.planDate))
          .toList();
      final takenByDay = <String, int>{};
      final takenSlotsToday = <String>{};
      for (final r in takenRecords) {
        takenByDay[r.planDate] = (takenByDay[r.planDate] ?? 0) + 1;
        if (r.planDate == todayKey) {
          takenSlotsToday.add('${r.medicineId}-${r.timeSlot}');
        }
      }

      // 今天：已到点的计划算应服；已经提前打卡的计划同样算应服，
      // 否则在提醒时间之前打卡会出现“应服 0 次”导致整页显示空状态。
      final todayExpected = schedules.where((s) {
        final due = toMin(s.timeText, s.timeSlot) <= nowMin;
        final taken = takenSlotsToday.contains('${s.medicineId}-${s.timeSlot}');
        return due || taken;
      }).length;

      int expected = 0;
      int taken = 0;
      takenByDay.forEach((day, cnt) {
        taken += cnt;
        expected += day == todayKey ? todayExpected : schedules.length;
      });
      // 今天即使还没打卡，已到点的计划也纳入应服统计。
      if (!takenByDay.containsKey(todayKey)) {
        expected += todayExpected;
      }

      final missed = math.max(0, expected - taken);
      final rate = expected > 0 ? taken / expected : 0.0;

      if (mounted) {
        setState(() {
          _expected = expected;
          _taken = taken;
          _missed = missed;
          _rate = rate;
          _medicineNames
            ..clear()
            ..addAll(medicines.map((m) => m.name));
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

  Future<void> _generateSummary() async {
    if (_summarizing) return;
    setState(() => _summarizing = true);
    try {
      final result = await AdherenceSummaryService.instance.generate(
        expected: _expected,
        taken: _taken,
        missed: _missed,
        rate: _rate,
        medicineNames: _medicineNames,
      );
      if (!mounted) return;
      setState(() => _summary = result);
    } on SummaryException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('小结生成失败，请稍后再试')),
        );
      }
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = (_rate * 100).toStringAsFixed(0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('服药统计'),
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
                : _expected <= 0 && _taken <= 0
                    ? _buildEmptyState()
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _buildRateCard(percent),
                          const SizedBox(height: 16),
                          _buildSummaryCard(),
                        ],
                      ),
      ),
    );
  }

  Widget _buildRateCard(String percent) {
    return Container(
      padding: const EdgeInsets.all(18),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('近 7 天依从率',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$percent%',
                  style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF5B8DD9))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('已服 $_taken / 应服 $_expected 次',
                        style: const TextStyle(fontSize: 14)),
                    const SizedBox(height: 4),
                    Text('漏服 $_missed 次',
                        style:
                            TextStyle(color: Colors.grey[600], fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _rate.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.grey.shade200,
              color: const Color(0xFF5B8DD9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.auto_awesome_outlined,
                color: Color(0xFF5B8DD9)),
            const SizedBox(width: 8),
            Text('AI 服药小结',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800])),
          ]),
          const SizedBox(height: 12),
          if (_summarizing)
            Row(children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text('小白正在复盘这一周的服药情况…',
                  style: TextStyle(color: Colors.grey[600])),
            ])
          else if (_summary.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F6FC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(_summary, style: const TextStyle(height: 1.5)),
            )
          else
            Text('根据近 7 天打卡记录生成小结与改进建议，仅供参考。',
                style: TextStyle(color: Colors.grey[600])),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _summarizing ? null : _generateSummary,
            icon: Icon(_summary.isEmpty
                ? Icons.auto_awesome_outlined
                : Icons.refresh),
            label: Text(_summary.isEmpty ? '生成服药小结' : '重新生成'),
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
          Text('读取统计数据失败',
              style: TextStyle(fontSize: 16, color: Colors.grey[700])),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _load, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.insights_outlined, size: 48, color: Colors.grey),
          const SizedBox(height: 16),
          Text('近 7 天还没有打卡记录',
              style: TextStyle(fontSize: 16, color: Colors.grey[700])),
          const SizedBox(height: 8),
          Text('完成几次服药打卡后，这里会生成依从率统计',
              style: const TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }
}
