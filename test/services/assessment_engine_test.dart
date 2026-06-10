import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/health_record.dart';
import 'package:elderly_health_manager/services/assessment_engine.dart';

const _testThresholdsJson = '''
{
  "bloodPressure": {
    "anchors": [
      {"age": 25, "systolicUpper": 130, "systolicLower": 90, "diastolicUpper": 85, "diastolicLower": 60},
      {"age": 65, "systolicUpper": 142, "systolicLower": 90, "diastolicUpper": 90, "diastolicLower": 60},
      {"age": 85, "systolicUpper": 152, "systolicLower": 95, "diastolicUpper": 90, "diastolicLower": 60}
    ],
    "highNormalOffset": 5,
    "lowNormalOffset": 5
  },
  "bmi": {
    "adult": {"minAge": 18, "maxAge": 64, "min": 18.5, "max": 23.9},
    "elder": {"minAge": 65, "maxAge": 79, "min": 20.0, "max": 26.9},
    "senior": {"minAge": 80, "maxAge": 120, "min": 22.0, "max": 27.0}
  },
  "bloodSugar": {
    "normalMin": 3.9,
    "normalMax": 6.1,
    "highThreshold": 7.0,
    "lowThreshold": 3.9,
    "elderlyLowThreshold": 4.4,
    "elderlyAgeThreshold": 70
  }
}
''';

AssessmentEngine createEngine() {
  return AssessmentEngine(jsonDecode(_testThresholdsJson) as Map<String, dynamic>);
}

void main() {
  group('AssessmentEngine - BloodPressure', () {
    test('normal BP at age 30 (linear interpolation)', () {
      final engine = createEngine();
      final result = engine.assessBp(30, 120, 80);
      expect(result.level, AssessmentLevel.normal);
    });

    test('high BP at age 70 (above elderly threshold)', () {
      final engine = createEngine();
      final result = engine.assessBp(70, 150, 95);
      expect(result.level, AssessmentLevel.high);
    });

    test('low BP below universal lower bounds', () {
      final engine = createEngine();
      final result = engine.assessBp(40, 85, 55);
      expect(result.level, AssessmentLevel.low);
    });

    test('high normal BP (close to upper bound)', () {
      final engine = createEngine();
      // age 25: systolicUpper=130, highNormalOffset=5 -> highNormal starts at 125
      final result = engine.assessBp(25, 127, 80);
      expect(result.level, AssessmentLevel.highNormal);
    });

    test('linear interpolation between anchors', () {
      final engine = createEngine();
      // age 45: between 25(130) and 65(142) -> 130 + (142-130)*(45-25)/(65-25) = 130 + 12*20/40 = 136
      // highNormal starts at 136-5=131, so 133 >= 131 -> highNormal
      final result = engine.assessBp(45, 133, 82);
      expect(result.level, AssessmentLevel.highNormal);
    });

    test('age below youngest anchor uses nearest', () {
      final engine = createEngine();
      // age 20 uses age 25 anchor: systolicUpper=130, diastolicUpper=85
      // systolic 124 below highNormal threshold 125, diastolic 75 below 80 -> normal
      final result = engine.assessBp(20, 124, 75);
      expect(result.level, AssessmentLevel.normal);
    });

    test('age above oldest anchor uses nearest', () {
      final engine = createEngine();
      // age 90: uses 85 anchor -> systolicUpper=152
      final result = engine.assessBp(90, 155, 88);
      expect(result.level, AssessmentLevel.high);
    });

    test('_worseLevel prioritizes high over low for mixed extremes', () {
      final engine = createEngine();
      // systolic=high, diastolic=low → overall should be high (or low, consistently)
      final result = engine.assessBp(30, 160, 40);
      // systolic 160 > upper → high; diastolic 40 < lower → low
      // worseLevel order: high=2, low=2 → returns first arg (systolic level = high)
      expect(result.level, AssessmentLevel.high);
    });
  });

  group('AssessmentEngine - BloodSugar', () {
    test('normal BS at any age', () {
      final engine = createEngine();
      final result = engine.assessBs(50, 5.2);
      expect(result.level, AssessmentLevel.normal);
    });

    test('high BS', () {
      final engine = createEngine();
      final result = engine.assessBs(50, 7.5);
      expect(result.level, AssessmentLevel.high);
    });

    test('low BS for young person (3.7 below 3.9)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 3.7);
      expect(result.level, AssessmentLevel.low);
    });

    test('low BS elderly threshold (4.2 below 4.4 for age 75)', () {
      final engine = createEngine();
      final result = engine.assessBs(75, 4.2);
      expect(result.level, AssessmentLevel.low);
    });

    test('4.2 is normal for young person (above 3.9)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 4.2);
      expect(result.level, AssessmentLevel.normal);
    });

    test('BS high normal (between normalMax and highThreshold)', () {
      final engine = createEngine();
      final result = engine.assessBs(40, 6.5);
      expect(result.level, AssessmentLevel.highNormal);
    });
  });

  group('AssessmentEngine - BMI', () {
    test('BMI for adult', () {
      final engine = createEngine();
      final result = engine.assessWeight(40, 70, 175);
      // BMI = 70/(1.75^2) = 22.9, adult range 18.5-23.9 -> normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('BMI for elder (65-79)', () {
      final engine = createEngine();
      final result = engine.assessWeight(70, 70, 170);
      // BMI = 70/(1.7^2) = 24.2, elder range 20-26.9 -> normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('BMI low for elder', () {
      final engine = createEngine();
      final result = engine.assessWeight(70, 50, 170);
      // BMI = 50/(1.7^2) = 17.3, elder min 20 -> low
      expect(result.level, AssessmentLevel.low);
    });

    test('BMI for senior (80+)', () {
      final engine = createEngine();
      final result = engine.assessWeight(82, 65, 165);
      // BMI = 65/(1.65^2) = 23.9, senior range 22-27 -> normal
      expect(result.level, AssessmentLevel.normal);
    });

    test('height zero returns normal (degraded)', () {
      final engine = createEngine();
      final result = engine.assessWeight(50, 70, 0);
      expect(result.level, AssessmentLevel.normal);
    });
  });

  group('AssessmentEngine - assessRecord', () {
    test('routes to BP assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'bp', value1: 150, value2: 95, unit: 'mmHg', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 70);
      expect(result.level, AssessmentLevel.high);
    });

    test('routes to BS assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'bs', value1: 5.0, value2: null, unit: 'mmol/L', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 50);
      expect(result.level, AssessmentLevel.normal);
    });

    test('routes to weight assessment', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'weight', value1: 70, value2: null, unit: 'kg', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 40, height: 175);
      expect(result.level, AssessmentLevel.normal);
    });

    test('unknown type returns normal', () {
      final engine = createEngine();
      final record = HealthRecord(type: 'unknown', value1: 100, value2: null, unit: '', recordTime: DateTime.now());
      final result = engine.assessRecord(record, 40);
      expect(result.level, AssessmentLevel.normal);
    });
  });
}