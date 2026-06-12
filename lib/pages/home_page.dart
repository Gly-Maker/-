import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'record_page.dart';
import 'history_page.dart';
import 'chart_page.dart';
import 'profile_page.dart';
import '../services/storage_service.dart';
import '../widgets/health_advice_card.dart';
import 'ai_chat_page.dart';

// 第一步：将主类改为 StatefulWidget
class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  // StatefulWidget 必须实现 createState 方法
  @override
  State<HomePage> createState() => _HomePageState();
}

// 第二步：创建对应的 State 类
class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final GlobalKey<HistoryPageState> _historyKey = GlobalKey<HistoryPageState>();

  final StorageService _storage = StorageService();
  Map<String, Map<String, dynamic>> _stats = {};
  bool _isStatsLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStatistics();
      _showProfileGuideIfNeeded();
    });
  }

  Future<void> _showProfileGuideIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenGuide = prefs.getBool('profile_guide_shown') ?? false;
    if (hasSeenGuide) return;

    final age = prefs.getString('profile_age') ?? '';
    final height = prefs.getString('profile_height') ?? '';
    if (age.isNotEmpty && height.isNotEmpty) {
      await prefs.setBool('profile_guide_shown', true);
      return;
    }

    if (mounted) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('完善个人信息', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          content: const Text(
            '为了给您更准确的健康评估，建议完善年龄、身高等信息。\n\n您可以稍后在"我的"页面中修改。',
            style: TextStyle(fontSize: 18),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('稍后再说', style: TextStyle(fontSize: 18)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _currentIndex = 2);
              },
              child: const Text('去完善', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      );
      await prefs.setBool('profile_guide_shown', true);
    }
  }

  Future<void> _loadStatistics() async {
    if (_isStatsLoading) return;
    _isStatsLoading = true;

    try {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      final monthStart = DateTime(now.year, now.month, 1);

      final allRecords = await _storage.getAllRecords();
      final weekRecords = allRecords
          .where((r) => r.recordTime.isAfter(weekAgo))
          .toList();
      final monthRecords = allRecords
          .where((r) => r.recordTime.isAfter(monthStart.subtract(const Duration(seconds: 1))))
          .toList();

      final Map<String, Map<String, dynamic>> stats = {};

      for (final type in ['bp', 'bs', 'weight']) {
        final typeWeekRecords = weekRecords.where((r) => r.type == type).toList();
        if (typeWeekRecords.isNotEmpty) {
          double sum1 = 0;
          double sum2 = 0;
          int count2 = 0;
          for (final r in typeWeekRecords) {
            sum1 += r.value1;
            if (r.value2 != null) {
              sum2 += r.value2!;
              count2++;
            }
          }
          stats[type] = {
            'avg1': sum1 / typeWeekRecords.length,
            'avg2': count2 > 0 ? sum2 / count2 : null,
            'count': typeWeekRecords.length,
          };
        } else {
          stats[type] = {'avg1': null, 'avg2': null, 'count': 0};
        }
      }

      stats['_total'] = {'monthly': monthRecords.length};

      if (mounted) {
        setState(() {
          _stats = stats;
          _isStatsLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ 加载统计数据失败: $e');
      _isStatsLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '健康管家',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
          ),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildHomeContent(),
          HistoryPage(key: _historyKey),
          const ProfilePage(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AiChatPage()),
          );
        },
        backgroundColor: Colors.blue,
        child: const Icon(Icons.chat_bubble_rounded, size: 28, color: Colors.white),
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  // 第四步：构建首页内容 (从 _pages 列表中提取出来的独立方法)
  Widget _buildHomeContent() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 问候语组件
            _buildGreeting(),
            const SizedBox(height: 30),

            // 快速操作卡片标题
            Text(
              '快速记录',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 15),

            // 三个主要功能卡片
            Row(
              children: [
                _buildActionCard(
                  icon: Icons.favorite,
                  label: '血压',
                  color: Colors.red,
                  onTap: (context) => _navigateToRecord(context, 'bp'),
                ),
                const SizedBox(width: 15),
                _buildActionCard(
                  icon: Icons.water_drop,
                  label: '血糖',
                  color: Colors.blue,
                  onTap: (context) => _navigateToRecord(context, 'bs'),
                ),
                const SizedBox(width: 15),
                _buildActionCard(
                  icon: Icons.monitor_weight,
                  label: '体重',
                  color: Colors.green,
                  onTap: (context) => _navigateToRecord(context, 'weight'),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // 健康建议卡片
            const HealthAdviceCard(),

            const SizedBox(height: 20),

            // 健康统计标题
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '健康统计',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const ChartPage()));
                  },
                  icon: const Icon(Icons.trending_up, size: 20),
                  label: const Text('趋势图表', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 统计数据面板
            _buildStatisticsPanel(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticsPanel() {
    if (_isStatsLoading && _stats.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final monthlyTotal = _stats['_total']?['monthly'] ?? 0;

    if (monthlyTotal == 0) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(Icons.bar_chart, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            const Text('暂无健康数据', style: TextStyle(fontSize: 20, color: Colors.grey)),
            const SizedBox(height: 4),
            const Text('开始记录后这里将显示统计信息', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return Column(
      children: [
        _buildStatCard(
          icon: Icons.favorite,
          label: '近7天平均血压',
          color: Colors.red,
          value: _formatBpStat(_stats['bp']),
          subtitle: '${_stats['bp']?['count'] ?? 0} 次记录',
        ),
        const SizedBox(height: 12),
        _buildStatCard(
          icon: Icons.water_drop,
          label: '近7天平均血糖',
          color: Colors.blue,
          value: _formatSingleStat(_stats['bs'], 'mmol/L'),
          subtitle: '${_stats['bs']?['count'] ?? 0} 次记录',
        ),
        const SizedBox(height: 12),
        _buildStatCard(
          icon: Icons.monitor_weight,
          label: '近7天平均体重',
          color: Colors.green,
          value: _formatSingleStat(_stats['weight'], 'kg'),
          subtitle: '${_stats['weight']?['count'] ?? 0} 次记录',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_month, size: 32, color: Colors.blue),
              const SizedBox(width: 12),
              Text('本月共记录', style: TextStyle(fontSize: 18, color: Colors.grey[700])),
              const SizedBox(width: 8),
              Text('$monthlyTotal 次', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blue)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required Color color,
    required String value,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
              ],
            ),
          ),
          Text(subtitle, style: TextStyle(fontSize: 14, color: Colors.grey[500])),
        ],
      ),
    );
  }

  String _formatBpStat(Map<String, dynamic>? stat) {
    if (stat == null || stat['avg1'] == null) return '暂无数据';
    final s = '${stat['avg1'].toStringAsFixed(0)}';
    final d = stat['avg2'] != null ? '/${stat['avg2'].toStringAsFixed(0)}' : '';
    return '$s$d mmHg';
  }

  String _formatSingleStat(Map<String, dynamic>? stat, String unit) {
    if (stat == null || stat['avg1'] == null) return '暂无数据';
    return '${stat['avg1'].toStringAsFixed(1)} $unit';
  }

  // 构建问候语
  Widget _buildGreeting() {
    final hour = DateTime.now().hour;
    String greeting;

    if (hour < 6) {
      greeting = '夜深了，注意休息';
    } else if (hour < 12) {
      greeting = '早上好，今天感觉如何？';
    } else if (hour < 18) {
      greeting = '下午好，记得按时测量';
    } else {
      greeting = '晚上好，今日数据记录了吗？';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          greeting,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '每日监测，健康相伴',
          style: TextStyle(
            fontSize: 18,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  // 构建功能卡片
  Widget _buildActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required Function(BuildContext) onTap,
  }) {
    return Builder(
      builder: (cardContext) {
        return Expanded(
          child: GestureDetector(
            onTap: () => onTap(cardContext),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withOpacity(0.3), width: 1),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 40,
                    color: color,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // 构建底部导航栏
  BottomNavigationBar _buildBottomNavBar() {
    return BottomNavigationBar(
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home, size: 30),
          label: '首页',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.assignment, size: 30),
          label: '记录',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person, size: 30),
          label: '我的',
        ),
      ],
      currentIndex: _currentIndex,
      selectedFontSize: 16,
      unselectedFontSize: 14,
      type: BottomNavigationBarType.fixed,
      onTap: (index) {
        setState(() {
          _currentIndex = index;
        });
        if (index == 0) {
          _loadStatistics();
        } else if (index == 1) {
          _historyKey.currentState?.loadRecords();
        }
      },
    );
  }

  // 导航到记录页面
  void _navigateToRecord(BuildContext context, String type) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecordPage(recordType: type),
      ),
    );
    _loadStatistics();
  }
}
