// 老年人健康数据模型
class HealthRecord {
  final int? id;
  final String type;           // 数据类型: 'bp'血压, 'bs'血糖, 'weight'体重
  final double value1;         // 主值 (如收缩压/血糖值)
  final double? value2;        // 副值 (如舒张压)
  final String unit;           // 单位: 'mmHg', 'mmol/L', 'kg'
  final DateTime recordTime;   // 记录时间
  final String? note;          // 备注

  // 适老化：大字体显示用的描述文本
  String get displayValue {
    switch(type) {
      case 'bp':
        return '${value1.toInt()}/${value2?.toInt()} $unit';
      default:
        return '${value1} $unit';
    }
  }

  String get displayType {
    const typeNames = {
      'bp': '血压',
      'bs': '血糖',
      'weight': '体重',
    };
    return typeNames[type] ?? '未知';
  }

  HealthRecord({
    this.id,
    required this.type,
    required this.value1,
    this.value2,
    required this.unit,
    required this.recordTime,
    this.note,
  });

  // 转换为Map，用于存储
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'value1': value1,
      'value2': value2,
      'unit': unit,
      'recordTime': recordTime.toIso8601String(),
      'note': note,
    };
  }

  // 从Map创建对象
  factory HealthRecord.fromMap(Map<String, dynamic> map) {
    return HealthRecord(
      id: map['id'],
      type: map['type'],
      value1: map['value1'],
      value2: map['value2'],
      unit: map['unit'],
      recordTime: DateTime.parse(map['recordTime']),
      note: map['note'],
    );
  }
}
