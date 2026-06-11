import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import '../services/storage_service.dart';
import '../services/assessment_engine.dart';
import '../services/export_service.dart';

class ChartPage extends StatefulWidget {
  final String? initialType;
  const ChartPage({Key? key, this.initialType}) : super(key: key);

  @override
  State<ChartPage> createState() => ChartPageState();
}

class ChartPageState extends State<ChartPage> {
  final StorageService _storage = StorageService();
  List<HealthRecord> _records = [];
  List<HealthRecord> _filteredRecords = [];
  bool _isLoading = true;
  String _selectedType = 'bp';
  int _dayRange = 7;
  AssessmentEngine? _engine;
  Map<String, double> _normalRange = {};
  int _userAge = 0;
  double _userHeight = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialType != null) {
      _selectedType = widget.initialType!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => loadData());
  }

  Future<void> loadData() async {
    setState(() => _isLoading = true);
    try {
      _records = await _storage.getRecordsByType(_selectedType);
      _records.sort((a, b) => a.recordTime.compareTo(b.recordTime));
      _applyDayFilter();
      await _loadNormalRange();
      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('❌ 加载图表数据失败: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadNormalRange() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _userAge = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
      _userHeight = double.tryParse(prefs.getString('profile_height') ?? '') ?? 0;

      if (_userAge <= 0) { _normalRange = {}; return; }

      final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
      _engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);

      switch (_selectedType) {
        case 'bp':
          final t = _engine!.getBpThresholds(_userAge);
          _normalRange = {
            'systolicUpper': t.systolicUpper, 'systolicLower': t.systolicLower,
            'diastolicUpper': t.diastolicUpper, 'diastolicLower': t.diastolicLower,
          };
        case 'bs':
          _normalRange = _engine!.getBsRange();
        case 'weight':
          _normalRange = _engine!.getWeightRange(_userAge, _userHeight) ?? {};
      }
    } catch (e) {
      debugPrint('⚠️ 加载正常范围失败: $e');
      _normalRange = {};
    }
  }

  void _applyDayFilter() {
    final cutoff = DateTime.now().subtract(Duration(days: _dayRange));
    _filteredRecords = _records.where((r) => r.recordTime.isAfter(cutoff)).toList();
  }

  String _getTypeName(String type) {
    switch (type) {
      case 'bp': return '血压';
      case 'bs': return '血糖';
      case 'weight': return '体重';
      default: return '未知';
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'bp': return Colors.red;
      case 'bs': return Colors.blue;
      case 'weight': return Colors.green;
      default: return Colors.grey;
    }
  }

  String _getUnit(String type) {
    switch (type) {
      case 'bp': return 'mmHg';
      case 'bs': return 'mmol/L';
      case 'weight': return 'kg';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('趋势图表', style: TextStyle(fontSize: 24)),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.ios_share, size: 28),
            tooltip: '导出数据',
            onSelected: (value) async {
              if (_records.isEmpty) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('暂无数据可导出', style: TextStyle(fontSize: 18)), backgroundColor: Colors.orange),
                  );
                }
                return;
              }
              if (value == 'report') {
                await ExportService().exportTextReport(_records);
              } else {
                await ExportService().exportCsv(_records);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: ListTile(
                leading: Icon(Icons.article, color: Colors.blue),
                title: Text('文字报告', style: TextStyle(fontSize: 18)),
                subtitle: Text('生成健康摘要，可分享给医生', style: TextStyle(fontSize: 14)),
                contentPadding: EdgeInsets.zero,
              )),
              PopupMenuItem(value: 'csv', child: ListTile(
                leading: Icon(Icons.table_chart, color: Colors.green),
                title: Text('导出 CSV', style: TextStyle(fontSize: 18)),
                subtitle: Text('导出全部原始数据表格', style: TextStyle(fontSize: 14)),
                contentPadding: EdgeInsets.zero,
              )),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildTypeSelector(),
                _buildDayRangeToggle(),
                Expanded(child: _buildChartArea()),
              ],
            ),
    );
  }

  Widget _buildTypeSelector() {
    const types = ['bp', 'bs', 'weight'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: types.map((t) {
          final selected = _selectedType == t;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: t == 'bp' ? 0 : 4,
                right: t == 'weight' ? 0 : 4,
              ),
              child: ChoiceChip(
                label: Text(_getTypeName(t), style: const TextStyle(fontSize: 16)),
                selected: selected,
                selectedColor: _getTypeColor(t).withOpacity(0.25),
                onSelected: (_) {
                  setState(() {
                    _selectedType = t;
                    _isLoading = true;
                  });
                  loadData();
                },
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDayRangeToggle() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text('时间范围', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
          const Spacer(),
          _buildDayButton(7, '近7天'),
          const SizedBox(width: 8),
          _buildDayButton(30, '近30天'),
        ],
      ),
    );
  }

  Widget _buildDayButton(int days, String label) {
    final selected = _dayRange == days;
    return TextButton(
      onPressed: selected
          ? null
          : () {
              setState(() {
                _dayRange = days;
                _applyDayFilter();
              });
            },
      style: TextButton.styleFrom(
        backgroundColor: selected ? Colors.blue : Colors.grey[200],
        foregroundColor: selected ? Colors.white : Colors.black87,
        textStyle: const TextStyle(fontSize: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      child: Text(label),
    );
  }

  Widget _buildChartArea() {
    if (_filteredRecords.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.show_chart, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              '近$_dayRange天暂无${_getTypeName(_selectedType)}记录',
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 20, 24),
      child: _selectedType == 'bp' ? _buildBpChart() : _buildSingleLineChart(),
    );
  }

  // ─── Blood Pressure Chart (dual line) ───

  Widget _buildBpChart() {
    final spots1 = <FlSpot>[];
    final spots2 = <FlSpot>[];
    for (int i = 0; i < _filteredRecords.length; i++) {
      final r = _filteredRecords[i];
      spots1.add(FlSpot(i.toDouble(), r.value1));
      if (r.value2 != null) {
        spots2.add(FlSpot(i.toDouble(), r.value2!));
      }
    }

    // Collect reference line values
    final refLines = <double>[];
    if (_normalRange.containsKey('systolicUpper')) {
      refLines.addAll([
        _normalRange['systolicUpper']!, _normalRange['systolicLower']!,
        _normalRange['diastolicUpper']!, _normalRange['diastolicLower']!,
      ]);
    }

    double maxY = 180;
    double minY = 40;
    for (final r in _filteredRecords) {
      if (r.value1 > maxY) maxY = r.value1;
      if (r.value2 != null && r.value2! > maxY) maxY = r.value2!;
      if (r.value1 < minY) minY = r.value1;
      if (r.value2 != null && r.value2! < minY) minY = r.value2!;
    }
    for (final v in refLines) {
      if (v > maxY) maxY = v; if (v < minY) minY = v;
    }
    maxY = (maxY + 20).ceilToDouble();
    minY = (minY - 20).floorToDouble().clamp(0, double.infinity);
    final yInterval = _calcYInterval(minY, maxY);

    return Column(
      children: [
        _buildLegend([
          const _LegendItem('收缩压', Colors.red),
          const _LegendItem('舒张压', Colors.pink),
          if (_normalRange.isNotEmpty) ...[
            _LegendItem('收缩正常上限', Colors.red.withAlpha(150)),
            _LegendItem('舒张正常上限', Colors.pink.withAlpha(150)),
          ],
        ]),
        const SizedBox(height: 8),
        Expanded(
          child: LineChart(
            LineChartData(
              minY: minY,
              maxY: maxY,
              gridData: _gridData(yInterval),
              titlesData: _titlesData(yInterval),
              borderData: _borderData(),
              lineBarsData: [
                _lineBarData(spots1, Colors.red, 3),
                _lineBarData(spots2, Colors.pink, 2.5),
              ],
              lineTouchData: _touchData(),
              extraLinesData: _normalRange.isNotEmpty ? ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(y: _normalRange['systolicUpper']!, color: Colors.red.withAlpha(150), strokeWidth: 1.5, dashArray: [6, 4]),
                  HorizontalLine(y: _normalRange['systolicLower']!, color: Colors.red.withAlpha(150), strokeWidth: 1.5, dashArray: [6, 4]),
                  HorizontalLine(y: _normalRange['diastolicUpper']!, color: Colors.pink.withAlpha(150), strokeWidth: 1.5, dashArray: [6, 4]),
                  HorizontalLine(y: _normalRange['diastolicLower']!, color: Colors.pink.withAlpha(150), strokeWidth: 1.5, dashArray: [6, 4]),
                ],
              ) : null,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Single Line Chart (BS / Weight) ───

  Widget _buildSingleLineChart() {
    final spots = <FlSpot>[];
    for (int i = 0; i < _filteredRecords.length; i++) {
      final r = _filteredRecords[i];
      spots.add(FlSpot(i.toDouble(), r.value1));
    }

    double maxY = 0;
    double minY = double.infinity;
    for (final r in _filteredRecords) {
      if (r.value1 > maxY) maxY = r.value1;
      if (r.value1 < minY) minY = r.value1;
    }
    // Expand range to include normal reference lines
    if (_normalRange.containsKey('upper')) {
      if (_normalRange['upper']! > maxY) maxY = _normalRange['upper']!;
      if (_normalRange['lower']! < minY) minY = _normalRange['lower']!;
    }
    double padding = (maxY - minY) * 0.3;
    if (padding < 1) padding = 5;
    if (_normalRange.isNotEmpty) {
      if (_normalRange['upper']! + 5 > maxY) maxY = _normalRange['upper']! + 10;
      if (_normalRange['lower']! - 5 < minY) minY = (_normalRange['lower']! - 10).clamp(0, double.infinity);
    }
    maxY = (maxY + padding).ceilToDouble();
    minY = (minY - padding).floorToDouble().clamp(0, double.infinity);
    final yInterval = _calcYInterval(minY, maxY);

    final color = _getTypeColor(_selectedType);

    return Column(
      children: [
        _buildLegend([
          _LegendItem(_getTypeName(_selectedType), color),
          if (_normalRange.isNotEmpty)
            _LegendItem('正常范围', Colors.green.withAlpha(180)),
        ]),
        const SizedBox(height: 8),
        Expanded(
          child: LineChart(
            LineChartData(
              minY: minY,
              maxY: maxY,
              gridData: _gridData(yInterval),
              titlesData: _titlesData(yInterval),
              borderData: _borderData(),
              lineBarsData: [_lineBarData(spots, color, 3)],
              lineTouchData: _touchData(),
              extraLinesData: _normalRange.isNotEmpty ? ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(y: _normalRange['upper']!, color: Colors.green.withAlpha(180), strokeWidth: 1.5, dashArray: [6, 4]),
                  HorizontalLine(y: _normalRange['lower']!, color: Colors.green.withAlpha(180), strokeWidth: 1.5, dashArray: [6, 4]),
                ],
              ) : null,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Shared chart config ───

  double _calcYInterval(double minY, double maxY) {
    final range = maxY - minY;
    if (range <= 10) return 1;
    if (range <= 30) return 5;
    if (range <= 60) return 10;
    if (range <= 150) return 20;
    return 50;
  }

  FlGridData _gridData(double interval) {
    return FlGridData(
      show: true,
      drawHorizontalLine: true,
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (value) => FlLine(
        color: Colors.grey.withOpacity(0.2),
        strokeWidth: 1,
      ),
    );
  }

  FlTitlesData _titlesData(double yInterval) {
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 50,
          interval: _filteredRecords.length > 8
              ? (_filteredRecords.length / 5).ceilToDouble()
              : 1,
          getTitlesWidget: (value, meta) {
            final idx = value.toInt();
            if (idx < 0 || idx >= _filteredRecords.length) {
              return const SizedBox.shrink();
            }
            final dt = _filteredRecords[idx].recordTime;
            return Transform.rotate(
              angle: -0.5,
              child: Text(
                '${dt.month}/${dt.day}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            );
          },
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 46,
          interval: yInterval,
          getTitlesWidget: (value, meta) {
            return Text(
              value.toInt().toString(),
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            );
          },
        ),
      ),
    );
  }

  FlBorderData _borderData() {
    return FlBorderData(
      show: true,
      border: Border(bottom: BorderSide(color: Colors.grey[300]!), left: BorderSide(color: Colors.grey[300]!)),
    );
  }

  LineTouchData _touchData() {
    return LineTouchData(
      touchTooltipData: LineTouchTooltipData(
        getTooltipItems: (touchedSpots) {
          return touchedSpots.map((spot) {
            final idx = spot.spotIndex;
            final record = _filteredRecords[idx];
            final value = spot.barIndex == 0
                ? record.value1.toStringAsFixed(1)
                : record.value2?.toStringAsFixed(1) ?? '-';
            return LineTooltipItem(
              '${_getTypeName(_selectedType)}: $value ${_getUnit(_selectedType)}',
              TextStyle(
                color: spot.bar.color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            );
          }).toList();
        },
      ),
      touchSpotThreshold: 30,
    );
  }

  LineChartBarData _lineBarData(List<FlSpot> spots, Color color, double width) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.3,
      color: color,
      barWidth: width,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: spots.length <= 14,
        getDotPainter: (spot, _, __, ___) =>
            FlDotCirclePainter(radius: 4, color: color, strokeWidth: 2, strokeColor: Colors.white),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.08),
      ),
    );
  }

  Widget _buildLegend(List<_LegendItem> items) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: items.map((item) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 16, height: 4, decoration: BoxDecoration(color: item.color, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 6),
              Text(item.label, style: const TextStyle(fontSize: 15)),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _LegendItem {
  final String label;
  final Color color;
  const _LegendItem(this.label, this.color);
}