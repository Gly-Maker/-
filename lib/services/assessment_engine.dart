import '../models/health_record.dart';

enum AssessmentLevel { normal, highNormal, high, low }

class AssessmentResult {
  final AssessmentLevel level;
  final String type;
  final String message;
  final double? bmi;

  const AssessmentResult({
    required this.level,
    required this.type,
    required this.message,
    this.bmi,
  });

  bool get isAbnormal => level == AssessmentLevel.high || level == AssessmentLevel.low;
}

class AssessmentEngine {
  final Map<String, dynamic> _thresholds;

  AssessmentEngine(this._thresholds);

  /// 获取指定年龄的血压正常范围，供图表等需要参考值的模块使用
  BpThresholds getBpThresholds(int age) => _interpolateBp(age);

  /// 获取指定年龄的血糖正常范围
  Map<String, double> getBsRange() {
    final bs = _thresholds['bloodSugar'] as Map<String, dynamic>;
    return {
      'upper': (bs['normalMax'] as num).toDouble(),
      'lower': (bs['normalMin'] as num).toDouble(),
    };
  }

  /// 获取指定年龄和身高的体重正常范围 (BMI → kg)
  Map<String, double>? getWeightRange(int age, double heightCm) {
    if (heightCm <= 0) return null;
    final bmiConfig = _thresholds['bmi'] as Map<String, dynamic>;
    double minBmi, maxBmi;
    final seniorMinAge = (bmiConfig['senior'] as Map<String, dynamic>)['minAge'] as int;
    final elderMinAge = (bmiConfig['elder'] as Map<String, dynamic>)['minAge'] as int;
    if (age >= seniorMinAge) {
      minBmi = (bmiConfig['senior']['min'] as num).toDouble();
      maxBmi = (bmiConfig['senior']['max'] as num).toDouble();
    } else if (age >= elderMinAge) {
      minBmi = (bmiConfig['elder']['min'] as num).toDouble();
      maxBmi = (bmiConfig['elder']['max'] as num).toDouble();
    } else {
      minBmi = (bmiConfig['adult']['min'] as num).toDouble();
      maxBmi = (bmiConfig['adult']['max'] as num).toDouble();
    }
    final h = heightCm / 100;
    return {'upper': maxBmi * h * h, 'lower': minBmi * h * h};
  }

  AssessmentResult assessRecord(HealthRecord record, int age, {double? height}) {
    switch (record.type) {
      case 'bp':
        return assessBp(age, record.value1, record.value2 ?? 0);
      case 'bs':
        return assessBs(age, record.value1);
      case 'weight':
        return assessWeight(age, record.value1, height ?? 0);
      default:
        return const AssessmentResult(level: AssessmentLevel.normal, type: '', message: '');
    }
  }

  AssessmentResult assessBp(int age, double systolic, double diastolic) {
    final t = _interpolateBp(age);
    final systolicLevel = _classifyWithOffset(systolic, t.systolicLower, t.systolicUpper, t.highNormalOffset, t.lowNormalOffset);
    final diastolicLevel = _classifyWithOffset(diastolic, t.diastolicLower, t.diastolicUpper, t.highNormalOffset, t.lowNormalOffset);
    final level = _worseLevel(systolicLevel, diastolicLevel);

    final sb = [
      if (level == AssessmentLevel.normal) '血压正常',
      if (level == AssessmentLevel.highNormal) '血压处于正常高值，建议关注',
      if (level == AssessmentLevel.high) '血压偏高',
      if (level == AssessmentLevel.low) '血压偏低',
    ].first;

    return AssessmentResult(level: level, type: 'bp', message: '$sb（收缩压 ${systolic.toInt()} / 舒张压 ${diastolic.toInt()} mmHg）');
  }

  AssessmentResult assessBs(int age, double glucose) {
    final bs = _thresholds['bloodSugar'] as Map<String, dynamic>;
    final highThreshold = (bs['highThreshold'] as num).toDouble();
    final lowThreshold = (bs['lowThreshold'] as num).toDouble();
    final normalMax = (bs['normalMax'] as num).toDouble();
    final elderlyLow = (bs['elderlyLowThreshold'] as num).toDouble();
    final elderlyAge = bs['elderlyAgeThreshold'] as int;

    final actualLowThreshold = age >= elderlyAge ? elderlyLow : lowThreshold;

    if (glucose >= highThreshold) {
      return AssessmentResult(level: AssessmentLevel.high, type: 'bs', message: '血糖偏高（$glucose mmol/L），请注意饮食控制');
    }
    if (glucose <= actualLowThreshold) {
      return AssessmentResult(level: AssessmentLevel.low, type: 'bs', message: '血糖偏低（$glucose mmol/L），建议及时补充糖分');
    }
    if (glucose > normalMax) {
      return AssessmentResult(level: AssessmentLevel.highNormal, type: 'bs', message: '血糖处于正常高值（$glucose mmol/L）');
    }
    return AssessmentResult(level: AssessmentLevel.normal, type: 'bs', message: '血糖正常（$glucose mmol/L）');
  }

  AssessmentResult assessWeight(int age, double weight, double height) {
    if (height <= 0) {
      return const AssessmentResult(level: AssessmentLevel.normal, type: 'weight', message: '请完善身高信息以评估体重');
    }

    final heightM = height / 100;
    final bmi = weight / (heightM * heightM);

    final bmiConfig = _thresholds['bmi'] as Map<String, dynamic>;
    double minBmi;
    double maxBmi;

    final senior = bmiConfig['senior'] as Map<String, dynamic>;
    final seniorMinAge = senior['minAge'] as int;
    if (age >= seniorMinAge) {
      minBmi = (senior['min'] as num).toDouble();
      maxBmi = (senior['max'] as num).toDouble();
    } else {
      final elder = bmiConfig['elder'] as Map<String, dynamic>;
      final elderMinAge = elder['minAge'] as int;
      if (age >= elderMinAge) {
        minBmi = (elder['min'] as num).toDouble();
        maxBmi = (elder['max'] as num).toDouble();
      } else {
        final adult = bmiConfig['adult'] as Map<String, dynamic>;
        minBmi = (adult['min'] as num).toDouble();
        maxBmi = (adult['max'] as num).toDouble();
      }
    }

    final level = _classifyValue(bmi, minBmi, maxBmi);
    final status = {
      AssessmentLevel.normal: '体重适宜',
      AssessmentLevel.high: '体重偏高',
      AssessmentLevel.low: '体重偏低',
    }[level]!;

    return AssessmentResult(
      level: level,
      type: 'weight',
      message: '$status（BMI ${bmi.toStringAsFixed(1)}）',
      bmi: bmi,
    );
  }

  BpThresholds _interpolateBp(int age) {
    final bp = _thresholds['bloodPressure'] as Map<String, dynamic>;
    final anchors = (bp['anchors'] as List<dynamic>).cast<Map<String, dynamic>>();
    final highNormalOffset = (bp['highNormalOffset'] as num).toDouble();
    final lowNormalOffset = (bp['lowNormalOffset'] as num).toDouble();

    if (age <= anchors.first['age']) {
      final a = anchors.first;
      return BpThresholds(
        systolicUpper: (a['systolicUpper'] as num).toDouble(),
        systolicLower: (a['systolicLower'] as num).toDouble(),
        diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
        diastolicLower: (a['diastolicLower'] as num).toDouble(),
        highNormalOffset: highNormalOffset,
        lowNormalOffset: lowNormalOffset,
      );
    }

    if (age >= anchors.last['age']) {
      final a = anchors.last;
      return BpThresholds(
        systolicUpper: (a['systolicUpper'] as num).toDouble(),
        systolicLower: (a['systolicLower'] as num).toDouble(),
        diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
        diastolicLower: (a['diastolicLower'] as num).toDouble(),
        highNormalOffset: highNormalOffset,
        lowNormalOffset: lowNormalOffset,
      );
    }

    for (int i = 0; i < anchors.length - 1; i++) {
      final a1 = anchors[i];
      final a2 = anchors[i + 1];
      final age1 = a1['age'] as int;
      final age2 = a2['age'] as int;
      if (age >= age1 && age <= age2) {
        final t = (age - age1) / (age2 - age1);
        return BpThresholds(
          systolicUpper: _lerp((a1['systolicUpper'] as num).toDouble(), (a2['systolicUpper'] as num).toDouble(), t),
          systolicLower: _lerp((a1['systolicLower'] as num).toDouble(), (a2['systolicLower'] as num).toDouble(), t),
          diastolicUpper: _lerp((a1['diastolicUpper'] as num).toDouble(), (a2['diastolicUpper'] as num).toDouble(), t),
          diastolicLower: _lerp((a1['diastolicLower'] as num).toDouble(), (a2['diastolicLower'] as num).toDouble(), t),
          highNormalOffset: highNormalOffset,
          lowNormalOffset: lowNormalOffset,
        );
      }
    }

    assert(false, 'interpolation should always match an anchor bracket');
    final a = anchors.first;
    return BpThresholds(
      systolicUpper: (a['systolicUpper'] as num).toDouble(),
      systolicLower: (a['systolicLower'] as num).toDouble(),
      diastolicUpper: (a['diastolicUpper'] as num).toDouble(),
      diastolicLower: (a['diastolicLower'] as num).toDouble(),
      highNormalOffset: highNormalOffset,
      lowNormalOffset: lowNormalOffset,
    );
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  AssessmentLevel _classifyValue(double value, double lower, double upper) {
    if (value > upper) return AssessmentLevel.high;
    if (value < lower) return AssessmentLevel.low;
    return AssessmentLevel.normal;
  }

  AssessmentLevel _classifyWithOffset(double value, double lower, double upper, double highOffset, double lowOffset) {
    if (value > upper) return AssessmentLevel.high;
    if (value < lower) return AssessmentLevel.low;
    if (value >= upper - highOffset) return AssessmentLevel.highNormal;
    if (value <= lower + lowOffset) return AssessmentLevel.highNormal;
    return AssessmentLevel.normal;
  }

  AssessmentLevel _worseLevel(AssessmentLevel a, AssessmentLevel b) {
    const order = {
      AssessmentLevel.normal: 0,
      AssessmentLevel.highNormal: 1,
      AssessmentLevel.high: 2,
      AssessmentLevel.low: 2,
    };
    return (order[a]! >= order[b]!) ? a : b;
  }
}

class BpThresholds {
  final double systolicUpper;
  final double systolicLower;
  final double diastolicUpper;
  final double diastolicLower;
  final double highNormalOffset;
  final double lowNormalOffset;

  const BpThresholds({
    required this.systolicUpper,
    required this.systolicLower,
    required this.diastolicUpper,
    required this.diastolicLower,
    required this.highNormalOffset,
    required this.lowNormalOffset,
  });
}