import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../services/storage_service.dart';
import '../services/export_service.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({Key? key}) : super(key: key);

  @override
  State<HistoryPage> createState() => HistoryPageState();
}

class HistoryPageState extends State<HistoryPage> {
  final StorageService _storage = StorageService();
  List<HealthRecord> _records = [];
  bool _isLoading = true;
  String _filterType = 'all';
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DateTime? _dateStart;
  DateTime? _dateEnd;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadRecords();
    });
  }

  Future<void> loadRecords() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      debugPrint('🔄 [loadRecords] 开始加载数据');
      final List<HealthRecord> loadedRecords = await _storage.getAllRecords();
      debugPrint('📦 [loadRecords] 从服务层获取到 ${loadedRecords.length} 条记录');

      // 按时间倒序排序
      loadedRecords.sort((a, b) => b.recordTime.compareTo(a.recordTime));

      if (mounted) {
        setState(() {
          _records = loadedRecords;
          _isLoading = false;
        });
        debugPrint('✅ [loadRecords] 状态更新完成，界面记录数: ${_records.length}');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ [loadRecords] 加载数据异常: $e');
      debugPrint('📜 堆栈: $stackTrace');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = '加载数据失败: $e';
        });
      }
    }
  }

  Widget _buildExportMenu() {
    return PopupMenuButton<String>(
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
        } else if (value == 'csv') {
          await ExportService().exportCsv(_records);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'report', child: ListTile(
          leading: Icon(Icons.article, color: Colors.blue),
          title: Text('文字报告', style: TextStyle(fontSize: 18)),
          subtitle: Text('生成健康摘要，可分享给医生', style: TextStyle(fontSize: 14)),
          contentPadding: EdgeInsets.zero,
        )),
        const PopupMenuItem(value: 'csv', child: ListTile(
          leading: Icon(Icons.table_chart, color: Colors.green),
          title: Text('导出 CSV', style: TextStyle(fontSize: 18)),
          subtitle: Text('导出全部原始数据表格', style: TextStyle(fontSize: 14)),
          contentPadding: EdgeInsets.zero,
        )),
      ],
    );
  }

  List<HealthRecord> get _filteredRecords {
    var result = _records;
    if (_filterType != 'all') {
      result = result.where((r) => r.type == _filterType).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((r) =>
        r.note?.toLowerCase().contains(q) == true ||
        r.value1.toString().contains(q) ||
        (r.value2?.toString().contains(q) == true) ||
        r.unit.toLowerCase().contains(q)
      ).toList();
    }
    if (_dateStart != null) {
      result = result.where((r) => !r.recordTime.isBefore(_dateStart!)).toList();
    }
    if (_dateEnd != null) {
      final end = _dateEnd!.add(const Duration(days: 1));
      result = result.where((r) => r.recordTime.isBefore(end)).toList();
    }
    return result;
  }

  String _getTypeDisplayName(String type) {
    switch (type) {
      case 'bp':
        return '血压';
      case 'bs':
        return '血糖';
      case 'weight':
        return '体重';
      default:
        return '记录';
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'bp':
        return Icons.favorite;
      case 'bs':
        return Icons.water_drop;
      case 'weight':
        return Icons.monitor_weight;
      default:
        return Icons.assignment;
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'bp':
        return Colors.red;
      case 'bs':
        return Colors.blue;
      case 'weight':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 60, color: Colors.red),
            const SizedBox(height: 20),
            Text(
              '加载数据时出错',
              style: TextStyle(fontSize: 22, color: Colors.grey[700]),
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? '未知错误',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: loadRecords,
              child: const Text('重试', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteRecord(HealthRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text(
          '确定要删除这条${_getTypeDisplayName(record.type)}记录吗？\n\n'
          '${record.displayValue}\n'
          '记录时间: ${_formatDateTime(record.recordTime)}',
          style: const TextStyle(fontSize: 18),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(fontSize: 18)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('确认删除', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );

    if (confirmed != true || record.id == null) return;

    try {
      final success = await _storage.deleteRecord(record.id!);
      if (!mounted) return;

      if (success) {
        await loadRecords();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_getTypeDisplayName(record.type)}记录已删除', style: const TextStyle(fontSize: 18)),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('删除失败，请重试', style: TextStyle(fontSize: 18)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ 删除记录异常: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('删除失败: $e', style: const TextStyle(fontSize: 18)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildRecordItem(HealthRecord record) {
    // 每个列表项独立try-catch，防止单个记录渲染失败影响整个列表
    try {
      return Card(
        margin: const EdgeInsets.only(bottom: 12, left: 8, right: 8),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(_getTypeIcon(record.type), color: _getTypeColor(record.type)),
                      const SizedBox(width: 8),
                      Text(
                        _getTypeDisplayName(record.type),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Text(
                    record.type == 'bp'
                        ? '${record.value1.toInt()}/${record.value2?.toInt()} ${record.unit}'
                        : '${record.value1} ${record.unit}',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '记录时间: ${_formatDateTime(record.recordTime)}',
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                  TextButton.icon(
                    onPressed: () => _deleteRecord(record),
                    icon: const Icon(Icons.delete_outline, size: 22),
                    label: const Text('删除', style: TextStyle(fontSize: 16)),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(80, 44),
                    ),
                  ),
                ],
              ),
              if (record.note != null && record.note!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '备注: ${record.note!}',
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    } catch (e) {
      debugPrint('❌ 构建记录项失败: $e, 记录ID: ${record.id}');
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('此条记录显示异常', style: TextStyle(color: Colors.red)),
        ),
      );
    }
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assignment_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 20),
          Text(
            '暂无健康记录',
            style: TextStyle(fontSize: 24, color: Colors.grey, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            '点击首页的按钮开始记录',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
        ],
      ),
    );
  }


  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '搜索备注、数值...',
          prefixIcon: const Icon(Icons.search, size: 24),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 22),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 16),
        onChanged: (v) => setState(() => _searchQuery = v),
      ),
    );
  }

  Widget _buildDateRangeRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: _buildDateChip(
              label: _dateStart != null
                  ? '${_dateStart!.month}/${_dateStart!.day} 起'
                  : '开始日期',
              color: _dateStart != null ? Colors.blue : Colors.grey[400]!,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dateStart ?? DateTime.now().subtract(const Duration(days: 30)),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _dateStart = picked);
              },
              onClear: _dateStart != null ? () => setState(() => _dateStart = null) : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildDateChip(
              label: _dateEnd != null
                  ? '至 ${_dateEnd!.month}/${_dateEnd!.day}'
                  : '结束日期',
              color: _dateEnd != null ? Colors.blue : Colors.grey[400]!,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dateEnd ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _dateEnd = picked);
              },
              onClear: _dateEnd != null ? () => setState(() => _dateEnd = null) : null,
            ),
          ),
          if (_dateStart != null || _dateEnd != null) ...[
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.clear_all, size: 22),
              tooltip: '清除日期筛选',
              onPressed: () => setState(() { _dateStart = null; _dateEnd = null; }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDateChip({required String label, required Color color, required VoidCallback onTap, VoidCallback? onClear}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          border: Border.all(color: color.withAlpha(100)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today, size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: TextStyle(fontSize: 14, color: color), overflow: TextOverflow.ellipsis)),
            if (onClear != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close, size: 16, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    const filters = [
      {'value': 'all', 'label': '全部'},
      {'value': 'bp', 'label': '血压'},
      {'value': 'bs', 'label': '血糖'},
      {'value': 'weight', 'label': '体重'},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
      child: Wrap(
        spacing: 8.0,
        children: filters.map((filter) {
          final isSelected = _filterType == filter['value'];
          return ChoiceChip(
            label: Text(filter['label']!, style: TextStyle(fontSize: 16)),
            selected: isSelected,
            onSelected: (selected) {
              if (selected) {
                setState(() {
                  _filterType = filter['value']!;
                });
              }
            },
            selectedColor: Colors.blue,
            labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 主构建方法外层包裹，防止整个页面崩溃
    try {
      return Scaffold(
        appBar: AppBar(
          title: const Text('历史记录', style: TextStyle(fontSize: 24)),
          centerTitle: true,
          actions: [
            _buildExportMenu(),
            IconButton(
              icon: const Icon(Icons.refresh, size: 28),
              onPressed: loadRecords,
              tooltip: '刷新',
            ),
          ],
        ),
        body: _errorMessage != null
            ? _buildErrorView()
            : _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
          children: [
            _buildFilterChips(),
            _buildSearchBar(),
            _buildDateRangeRow(),
            if (_filteredRecords.length < _records.length)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text('找到 ${_filteredRecords.length} 条记录（共 ${_records.length} 条）',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600])),
              ),
            Expanded(
              child: _records.isEmpty
                  ? _buildEmptyView()
                  : RefreshIndicator(
                onRefresh: loadRecords,
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: _filteredRecords.length,
                  itemBuilder: (context, index) {
                    return _buildRecordItem(_filteredRecords[index]);
                  },
                ),
              ),
            ),
          ],
        ),
      );
    } catch (e, stackTrace) {
      // 如果页面构建本身崩溃，显示降级UI
      debugPrint('❌ HistoryPage 构建崩溃: $e');
      debugPrint('📜 堆栈: $stackTrace');
      return Scaffold(
        appBar: AppBar(title: const Text('历史记录')),
        body: _buildErrorView(),
      );
    }
  }
}
