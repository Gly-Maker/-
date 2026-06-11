import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import '../services/storage_service.dart';
import '../services/assessment_engine.dart';
import 'chart_page.dart';

class FamilyDashboardPage extends StatefulWidget {
  const FamilyDashboardPage({Key? key}) : super(key: key);

  @override
  State<FamilyDashboardPage> createState() => _FamilyDashboardPageState();
}

class _FamilyDashboardPageState extends State<FamilyDashboardPage> {
  final StorageService _storage = StorageService();
  Map<String, HealthRecord?> _latest = {};
  Map<String, Map<String, dynamic>> _weekStats = {};
  List<HealthRecord> _recentRecords = [];
  bool _isLoading = true;
  AssessmentEngine? _engine;
  int _userAge = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // 加载引擎和用户年龄
      if (_engine == null) {
        final prefs = await SharedPreferences.getInstance();
        _userAge = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
        final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
        _engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);
      }


      final all = await _storage.getAllRecords();
      all.sort((a, b) => b.recordTime.compareTo(a.recordTime));

      // Latest per type
      final latest = <String, HealthRecord?>{};
      for (final type in ['bp', 'bs', 'weight']) {
        final match = all.where((r) => r.type == type).toList();
        match.sort((a, b) => b.recordTime.compareTo(a.recordTime));
        latest[type] = match.isNotEmpty ? match.first : null;
      }

      // 7-day stats
      final weekAgo = DateTime.now().subtract(const Duration(days: 7));
      final weekRecords = all.where((r) => r.recordTime.isAfter(weekAgo)).toList();
      final stats = <String, Map<String, dynamic>>{};
      for (final type in ['bp', 'bs', 'weight']) {
        final typed = weekRecords.where((r) => r.type == type).toList();
        if (typed.isEmpty) {
          stats[type] = {'count': 0};
          continue;
        }
        double max1 = typed.first.value1;
        double min1 = typed.first.value1;
        double? max2;
        double? min2;
        for (final r in typed) {
          if (r.value1 > max1) max1 = r.value1;
          if (r.value1 < min1) min1 = r.value1;
          if (r.value2 != null) {
            max2 = max2 == null ? r.value2! : (r.value2! > max2 ? r.value2! : max2);
            min2 = min2 == null ? r.value2! : (r.value2! < min2 ? r.value2! : min2);
          }
        }
        stats[type] = {
          'count': typed.length,
          'max1': max1,
          'min1': min1,
          'max2': max2,
          'min2': min2,
        };
      }

      setState(() {
        _latest = latest;
        _weekStats = stats;
        _recentRecords = all.take(5).toList();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ 加载家属仪表盘失败: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('家属关怀', style: TextStyle(fontSize: 24)),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBanner(),
                    const SizedBox(height: 20),
                    _buildSnapshotRow(),
                    const SizedBox(height: 20),
                    _buildWeekSummary(),
                    const SizedBox(height: 20),
                    _buildRecentList(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildBanner() {
    final bpLatest = _latest['bp'];
    final bsLatest = _latest['bs'];
    final warnings = <String>[];

    if (bpLatest != null && _engine != null) {
      final bpResult = _engine!.assessBp(_userAge, bpLatest.value1, bpLatest.value2 ?? 0);
      if (bpResult.level == AssessmentLevel.high) warnings.add('血压偏高');
      if (bpResult.level == AssessmentLevel.low) warnings.add('血压偏低');
    }
    if (bsLatest != null && _engine != null) {
      final bsResult = _engine!.assessBs(_userAge, bsLatest.value1);
      if (bsResult.level == AssessmentLevel.high) warnings.add('血糖偏高');
      if (bsResult.level == AssessmentLevel.low) warnings.add('血糖偏低');
    }

    if (warnings.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('近期健康数据正常', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber, color: Colors.orange, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('需要关注', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.orange)),
                Text(warnings.join('，'), style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSnapshotRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('最新健康快照', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _snapshotCard('bp', '血压', Icons.favorite, Colors.red, 'mmHg')),
            const SizedBox(width: 12),
            Expanded(child: _snapshotCard('bs', '血糖', Icons.water_drop, Colors.blue, 'mmol/L')),
            const SizedBox(width: 12),
            Expanded(child: _snapshotCard('weight', '体重', Icons.monitor_weight, Colors.green, 'kg')),
          ],
        ),
      ],
    );
  }

  Widget _snapshotCard(String type, String label, IconData icon, Color color, String unit) {
    final record = _latest[type];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
          const SizedBox(height: 4),
          if (record == null)
            Text('--', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey[400]))
          else ...[
            Text(
              type == 'bp'
                  ? '${record.value1.toInt()}/${record.value2?.toInt() ?? "--"}'
                  : record.value1.toStringAsFixed(1),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
            ),
            Text(_relativeTime(record.recordTime), style: TextStyle(fontSize: 12, color: Colors.grey[500])),
          ],
        ],
      ),
    );
  }

  Widget _buildWeekSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('近7天概览', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        _weekSummaryCard('bp', '血压', Icons.favorite, Colors.red, 'mmHg'),
        const SizedBox(height: 8),
        _weekSummaryCard('bs', '血糖', Icons.water_drop, Colors.blue, 'mmol/L'),
        const SizedBox(height: 8),
        _weekSummaryCard('weight', '体重', Icons.monitor_weight, Colors.green, 'kg'),
      ],
    );
  }

  Widget _weekSummaryCard(String type, String label, IconData icon, Color color, String unit) {
    final s = _weekStats[type] ?? {'count': 0};
    final count = s['count'] as int;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
          if (count == 0)
            Text('暂无记录', style: TextStyle(color: Colors.grey[500], fontSize: 15))
          else ...[
            if (type == 'bp')
              Text(
                '${(s['max1'] as num).toInt()}/${(s['max2'] as num?)?.toInt() ?? "--"} ~ ${(s['min1'] as num).toInt()}/${(s['min2'] as num?)?.toInt() ?? "--"} $unit',
                style: TextStyle(fontSize: 15, color: color),
              )
            else
              Text(
                '${(s['max1'] as num).toStringAsFixed(1)} ~ ${(s['min1'] as num).toStringAsFixed(1)} $unit',
                style: TextStyle(fontSize: 15, color: color),
              ),
            const SizedBox(width: 8),
            Text('${count}次', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('最近记录', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            TextButton(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const ChartPage()));
              },
              child: const Text('查看趋势 →', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_recentRecords.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Text('暂无记录', style: TextStyle(fontSize: 18, color: Colors.grey)),
            ),
          )
        else
          ..._recentRecords.map(_buildRecordTile),
      ],
    );
  }

  Widget _buildRecordTile(HealthRecord r) {
    final color = _typeColor(r.type);
    final icon = _typeIcon(r.type);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: color, size: 28),
        title: Text(_typeName(r.type), style: const TextStyle(fontSize: 18)),
        subtitle: Text('${_formatDate(r.recordTime)} · ${_relativeTime(r.recordTime)}',
            style: const TextStyle(fontSize: 14)),
        trailing: Text(
          r.type == 'bp'
              ? '${r.value1.toInt()}/${r.value2?.toInt() ?? "--"} mmHg'
              : '${r.value1} ${_unit(r.type)}',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
        ),
      ),
    );
  }

  String _typeName(String t) {
    switch (t) {
      case 'bp': return '血压';
      case 'bs': return '血糖';
      case 'weight': return '体重';
      default: return '未知';
    }
  }

  Color _typeColor(String t) {
    switch (t) {
      case 'bp': return Colors.red;
      case 'bs': return Colors.blue;
      case 'weight': return Colors.green;
      default: return Colors.grey;
    }
  }

  IconData _typeIcon(String t) {
    switch (t) {
      case 'bp': return Icons.favorite;
      case 'bs': return Icons.water_drop;
      case 'weight': return Icons.monitor_weight;
      default: return Icons.assignment;
    }
  }

  String _unit(String t) {
    switch (t) {
      case 'bp': return 'mmHg';
      case 'bs': return 'mmol/L';
      case 'weight': return 'kg';
      default: return '';
    }
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    if (diff.inDays < 30) return '${diff.inDays}天前';
    return '${diff.inDays ~/ 30}个月前';
  }

  String _formatDate(DateTime dt) {
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}