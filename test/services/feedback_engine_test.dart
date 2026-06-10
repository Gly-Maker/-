import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_health_manager/models/health_record.dart';
import 'package:elderly_health_manager/services/feedback_engine.dart';

const _testRecipesJson = '''
{
  "recipes": [
    {"id": "r001", "name": "木耳炒山药", "tags": ["低盐", "高纤维", "降压"], "suitableFor": ["高血压"], "avoidFor": [], "season": "全年"},
    {"id": "r002", "name": "荞麦面", "tags": ["低GI", "高纤维", "降糖"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r003", "name": "清蒸鲈鱼", "tags": ["低盐", "高蛋白", "低脂"], "suitableFor": ["高血压", "高血脂"], "avoidFor": [], "season": "全年"},
    {"id": "r004", "name": "番茄菌菇汤", "tags": ["低盐", "低脂", "高纤维"], "suitableFor": ["高血压", "糖尿病"], "avoidFor": [], "season": "全年"},
    {"id": "r005", "name": "苦瓜炒牛肉", "tags": ["低GI", "降糖", "高蛋白"], "suitableFor": ["糖尿病"], "avoidFor": [], "season": "夏季"}
  ]
}
''';

void main() {
  group('FeedbackEngine - Trend Analysis', () {
    test('stable trend when values are close', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(130, 80, 1),
        _bp(132, 82, 2),
        _bp(131, 81, 3),
        _bp(133, 80, 4),
        _bp(130, 82, 5),
      ];
      final trend = engine.analyzeTrend(records);
      expect(trend, TrendType.stable);
    });

    test('rising trend when recent values higher', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(120, 75, 6),
        _bp(122, 76, 5),
        _bp(125, 78, 4),
        _bp(135, 82, 3),
        _bp(138, 85, 2),
        _bp(142, 88, 1),
      ];
      final trend = engine.analyzeTrend(records);
      expect(trend, TrendType.rising);
    });

    test('falling trend when recent values lower', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(145, 90, 6),
        _bp(140, 88, 5),
        _bp(135, 85, 4),
        _bp(128, 80, 3),
        _bp(125, 78, 2),
        _bp(122, 75, 1),
      ];
      final trend = engine.analyzeTrend(records);
      expect(trend, TrendType.falling);
    });

    test('volatile trend when change exceeds 20%', () {
      final engine = FeedbackEngine();
      final records = [
        _bp(100, 70, 6),
        _bp(102, 72, 5),
        _bp(105, 75, 4),
        _bp(140, 85, 3),
        _bp(145, 88, 2),
        _bp(150, 90, 1),
      ];
      final trend = engine.analyzeTrend(records);
      expect(trend, TrendType.volatile);
    });

    test('empty records returns noData', () {
      final engine = FeedbackEngine();
      final trend = engine.analyzeTrend([]);
      expect(trend, TrendType.noData);
    });

    test('single record returns noData', () {
      final engine = FeedbackEngine();
      final trend = engine.analyzeTrend([_bp(130, 80, 0)]);
      expect(trend, TrendType.noData);
    });
  });

  group('FeedbackEngine - Recipe Matching', () {
    test('high BP recommends low-salt recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched, isNotEmpty);
      expect(matched.any((r) => r['id'] == 'r001'), true);
      expect(matched.any((r) => r['id'] == 'r003'), true);
    });

    test('high BS recommends low-GI recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['糖尿病'],
        bpAbnormal: false,
        bsAbnormal: true,
      );
      expect(matched.any((r) => r['id'] == 'r002'), true);
    });

    test('both high BP and BS finds intersection', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压', '糖尿病'],
        bpAbnormal: true,
        bsAbnormal: true,
      );
      expect(matched.any((r) => r['id'] == 'r004'), true);
    });

    test('all normal recommends balanced recipes', () {
      final engine = FeedbackEngine();
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: [],
        bpAbnormal: false,
        bsAbnormal: false,
      );
      expect(matched.length, greaterThanOrEqualTo(1));
    });
  });

  group('FeedbackEngine - Dedup', () {
    test('excludes recently recommended recipes', () {
      final engine = FeedbackEngine();
      engine.addToRecentRecommendations(['r001', 'r003']);
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched.any((r) => r['id'] == 'r001'), false);
      expect(matched.any((r) => r['id'] == 'r003'), false);
    });

    test('clears expired recommendations after 24 hours', () {
      final engine = FeedbackEngine();
      engine.addToRecentRecommendations(['r001'], timestamp: DateTime.now().subtract(const Duration(hours: 25)));
      final recipes = (jsonDecode(_testRecipesJson)['recipes'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final matched = engine.matchRecipes(
        recipes,
        diseases: ['高血压'],
        bpAbnormal: true,
        bsAbnormal: false,
      );
      expect(matched.any((r) => r['id'] == 'r001'), true);
    });
  });
}

HealthRecord _bp(double systolic, double diastolic, int daysAgo) {
  return HealthRecord(
    id: daysAgo,
    type: 'bp',
    value1: systolic,
    value2: diastolic,
    unit: 'mmHg',
    recordTime: DateTime.now().subtract(Duration(days: daysAgo)),
  );
}