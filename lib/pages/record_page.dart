import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';
import '../services/storage_service.dart';
import '../services/alert_service.dart';
import '../services/assessment_engine.dart';
import '../services/feedback_engine.dart';
import '../widgets/feedback_dialog.dart';
import '../widgets/health_advice_card.dart';


class RecordPage extends StatefulWidget {
  final String? recordType; // 接收传入的记录类型：'bp'、'bs'、'weight'

  const RecordPage({Key? key, this.recordType}) : super(key: key);

  @override
  _RecordPageState createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _value1Controller = TextEditingController();
  final TextEditingController _value2Controller = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _selectedType = 'bp'; // 默认血压
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  // 血压正常范围参考值
  static const Map<String, Map<String, double>> _normalRanges = {
    'bp': {'min': 60, 'max': 180}, // 收缩压范围
    'bs': {'min': 3.9, 'max': 6.1}, // 空腹血糖范围 (mmol/L)
    'weight': {'min': 30, 'max': 150}, // 体重范围 (kg)
  };

  // 血压舒张压范围
  static const Map<String, double> _bpValue2Range = {
    'min': 40,
    'max': 120,
  };

  @override
  void initState() {
    super.initState();
    // 如果有传入类型，则使用传入的类型
    if (widget.recordType != null) {
      _selectedType = widget.recordType!;
    }
  }

  @override
  void dispose() {
    _value1Controller.dispose();
    _value2Controller.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // 获取类型显示名称
  String _getTypeDisplayName(String type) {
    switch (type) {
      case 'bp':
        return '血压';
      case 'bs':
        return '血糖';
      case 'weight':
        return '体重';
      default:
        return '未知';
    }
  }

  // 获取单位
  String _getUnit(String type) {
    switch (type) {
      case 'bp':
        return 'mmHg';
      case 'bs':
        return 'mmol/L';
      case 'weight':
        return 'kg';
      default:
        return '';
    }
  }

  // 验证输入值
  String? _validateValue(String? value, String type, {bool isValue2 = false}) {
    if (value == null || value.isEmpty) {
      return '请输入数值';
    }

    final numValue = double.tryParse(value);
    if (numValue == null) {
      return '请输入有效的数字';
    }

    if (isValue2) {
      // 验证舒张压
      if (numValue < _bpValue2Range['min']! || numValue > _bpValue2Range['max']!) {
        return '舒张压应在${_bpValue2Range['min']}-${_bpValue2Range['max']}之间';
      }
    } else {
      // 验证主值
      final range = _normalRanges[type]!;
      if (numValue < range['min']! || numValue > range['max']!) {
        return '${_getTypeDisplayName(type)}应在${range['min']}-${range['max']}之间';
      }
    }

    return null;
  }

  // 选择日期
  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            dialogBackgroundColor: Colors.white,
            textTheme: const TextTheme(
              bodyLarge: TextStyle(fontSize: 20), // 适老化大字体
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  // 选择时间
  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            textTheme: const TextTheme(
              bodyLarge: TextStyle(fontSize: 20), // 适老化大字体
            ),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              alwaysUse24HourFormat: false,
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  // 保存记录
  Future<void> _saveRecord() async {
    if (!_formKey.currentState!.validate()) return;

    // 合并日期和时间
    final recordDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    // 创建健康记录对象
    final record = HealthRecord(
      id: DateTime.now().millisecondsSinceEpoch,
      type: _selectedType,
      value1: double.parse(_value1Controller.text),
      value2: _selectedType == 'bp' ? double.parse(_value2Controller.text) : null,
      unit: _getUnit(_selectedType),
      recordTime: recordDateTime,
      note: _noteController.text.isNotEmpty ? _noteController.text : null,
    );

    debugPrint('💾 [RecordPage] 准备保存记录: ${record.toMap()}');

    try {
      final storage = StorageService();
      final success = await storage.saveRecord(record);

      if (!mounted) return;

      if (success) {
        debugPrint('✅ [RecordPage] 保存成功');
        await AlertService().checkAfterSave(record);

        // Show feedback dialog
        await _showFeedbackIfAvailable(record);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_getTypeDisplayName(_selectedType)}记录已保存',
              style: const TextStyle(fontSize: 18),
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, true);
      } else {
        debugPrint('❌ [RecordPage] StorageService 保存返回 false');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('保存失败，请重试', style: TextStyle(fontSize: 18)),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('❌ [RecordPage] 保存异常: $e');
      debugPrint('📜 堆栈: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('保存失败: $e', style: const TextStyle(fontSize: 18)),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _showFeedbackIfAvailable(HealthRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final age = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
      final heightStr = prefs.getString('profile_height');
      final height = double.tryParse(heightStr ?? '');
      if (age <= 0 || !mounted) return;

      final jsonStr = await rootBundle.loadString('assets/assessment_thresholds.json');
      final engine = AssessmentEngine(jsonDecode(jsonStr) as Map<String, dynamic>);
      final assessment = engine.assessRecord(record, age, height: height);

      final records = await StorageService().getRecordsByType(record.type);
      final feedbackEngine = FeedbackEngine();
      final trend = feedbackEngine.analyzeTrend(records);
      final trendDesc = feedbackEngine.describeTrend(trend, record.displayType);

      List<Map<String, dynamic>> recipes = [];
      try {
        final recipeJson = await rootBundle.loadString('assets/recipes.json');
        final allRecipes = (jsonDecode(recipeJson)['recipes'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final diseasesStr = prefs.getString('profile_diseases') ?? '';
        final diseases = diseasesStr.split(',').where((s) => s.isNotEmpty).toList();
        recipes = feedbackEngine.matchRecipes(
          allRecipes,
          diseases: diseases,
          bpAbnormal: record.type == 'bp' && assessment.isAbnormal,
          bsAbnormal: record.type == 'bs' && assessment.isAbnormal,
        );
      } catch (_) {}

      // Save to health advice card
      await HealthAdviceCard.save(
        assessment.message,
        recipes.isNotEmpty ? recipes.first['name'] as String? : null,
      );

      if (mounted) {
        await FeedbackDialog.show(
          context,
          assessment: assessment,
          trend: trend,
          trendDescription: trendDesc,
          recipes: recipes,
        );
      }
    } catch (e) {
      debugPrint('❌ 反馈弹窗加载失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '记录${_getTypeDisplayName(_selectedType)}',
          style: const TextStyle(fontSize: 24),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 记录类型选择
              _buildTypeSelector(),

              const SizedBox(height: 30),

              // 数值输入区域
              _buildValueInputs(),

              const SizedBox(height: 30),

              // 记录时间
              _buildDateTimeSelector(),

              const SizedBox(height: 30),

              // 备注
              _buildNoteInput(),

              const SizedBox(height: 40),

              // 保存按钮
              _buildSaveButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '记录类型',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.blue[900],
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _selectedType,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          style: const TextStyle(fontSize: 18, color: Colors.black87),
          items: const [
            DropdownMenuItem(
              value: 'bp',
              child: Text('血压', style: TextStyle(fontSize: 18, color: Colors.black87)),
            ),
            DropdownMenuItem(
              value: 'bs',
              child: Text('血糖', style: TextStyle(fontSize: 18, color: Colors.black87)),
            ),
            DropdownMenuItem(
              value: 'weight',
              child: Text('体重', style: TextStyle(fontSize: 18, color: Colors.black87)),
            ),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _selectedType = value;
                // 清空输入框
                _value1Controller.clear();
                _value2Controller.clear();
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildValueInputs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '测量数值',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 10),

        // 血压需要两个输入框
        if (_selectedType == 'bp') ...[
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _value1Controller,
                  decoration: InputDecoration(
                    labelText: '收缩压',
                    hintText: '请输入收缩压',
                    suffixText: 'mmHg',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  style: const TextStyle(fontSize: 18),
                  keyboardType: TextInputType.number,
                  validator: (value) => _validateValue(value, 'bp'),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: TextFormField(
                  controller: _value2Controller,
                  decoration: InputDecoration(
                    labelText: '舒张压',
                    hintText: '请输入舒张压',
                    suffixText: 'mmHg',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  style: const TextStyle(fontSize: 18),
                  keyboardType: TextInputType.number,
                  validator: (value) => _validateValue(value, 'bp', isValue2: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '正常范围：收缩压 90-140 mmHg，舒张压 60-90 mmHg',
            style: TextStyle(
              fontSize: 16,
              color: Colors.blue[700],
            ),
          ),
        ],

        // 血糖或体重只需要一个输入框
        if (_selectedType != 'bp') ...[
          TextFormField(
            controller: _value1Controller,
            decoration: InputDecoration(
              labelText: _getTypeDisplayName(_selectedType),
              hintText: '请输入${_getTypeDisplayName(_selectedType)}',
              suffixText: _getUnit(_selectedType),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            style: const TextStyle(fontSize: 18),
            keyboardType: TextInputType.number,
            validator: (value) => _validateValue(value, _selectedType),
          ),
          const SizedBox(height: 10),
          Text(
            _selectedType == 'bs'
                ? '正常范围：3.9-6.1 mmol/L（空腹）'
                : '正常范围：30-150 kg',
            style: TextStyle(
              fontSize: 16,
              color: Colors.blue[700],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDateTimeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '记录时间',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _selectDate,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                icon: const Icon(Icons.calendar_today, size: 24),
                label: Text(
                  '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _selectTime,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                icon: const Icon(Icons.access_time, size: 24),
                label: Text(
                  '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '默认使用当前时间，如需修改请点击上方按钮',
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildNoteInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '备注（可选）',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _noteController,
          decoration: InputDecoration(
            hintText: '例如：服药后测量、晨起空腹等',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
          style: const TextStyle(fontSize: 18),
          maxLines: 3,
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _saveRecord,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 18),
          textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.save, size: 28),
            SizedBox(width: 10),
            Text('保存记录'),
          ],
        ),
      ),
    );
  }
}
