import '../models/health_record.dart';

enum TrendType { rising, falling, stable, volatile, noData }

class FeedbackEngine {
  final List<_RecentRecipe> _recentRecipes = [];

  TrendType analyzeTrend(List<HealthRecord> records) {
    if (records.length < 2) return TrendType.noData;

    final sorted = List<HealthRecord>.from(records)
      ..sort((a, b) => a.recordTime.compareTo(b.recordTime));

    final values = sorted.map((r) => r.value1).toList();
    if (values.length < 3) return TrendType.noData;

    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final range = maxVal - minVal;

    if (range == 0) return TrendType.stable;

    final mid = values.length ~/ 2;
    final firstHalf = values.sublist(0, mid);
    final secondHalf = values.sublist(mid);

    final firstAvg = firstHalf.reduce((a, b) => a + b) / firstHalf.length;
    if (firstAvg == 0) return TrendType.stable;
    final secondAvg = secondHalf.reduce((a, b) => a + b) / secondHalf.length;

    final changePercent = ((secondAvg - firstAvg) / firstAvg * 100).abs();

    if (changePercent > 20) return TrendType.volatile;
    if (secondAvg > firstAvg * 1.05) return TrendType.rising;
    if (firstAvg > secondAvg * 1.05) return TrendType.falling;
    return TrendType.stable;
  }

  List<Map<String, dynamic>> matchRecipes(
    List<Map<String, dynamic>> allRecipes, {
    required List<String> diseases,
    required bool bpAbnormal,
    required bool bsAbnormal,
    int count = 3,
  }) {
    _cleanExpiredRecommendations();

    var candidates = List<Map<String, dynamic>>.from(allRecipes);

    final recentIds = _recentRecipes.map((r) => r.recipeId).toSet();
    candidates = candidates.where((r) => !recentIds.contains(r['id'])).toList();

    if (candidates.isEmpty) {
      candidates = List<Map<String, dynamic>>.from(allRecipes);
      _recentRecipes.clear();
    }

    final scored = candidates.map((r) {
      int score = 0;
      final tags = (r['tags'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final suitableFor = (r['suitableFor'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final avoidFor = (r['avoidFor'] as List?)?.map((e) => e.toString()).toList() ?? [];

      for (final disease in diseases) {
        if (suitableFor.contains(disease)) score += 3;
        if (avoidFor.contains(disease)) score -= 10;
      }

      if (bpAbnormal) {
        if (tags.contains('低盐') || tags.contains('降压')) score += 3;
      }
      if (bsAbnormal) {
        if (tags.contains('低GI') || tags.contains('降糖')) score += 3;
      }
      if (!bpAbnormal && !bsAbnormal) {
        if (tags.contains('均衡营养')) score += 2;
      }

      return MapEntry(r, score);
    }).toList();

    scored.sort((a, b) => b.value.compareTo(a.value));

    final result = scored.take(count).map((e) => e.key).toList();
    _recentRecipes.addAll(result.map((r) => _RecentRecipe(r['id'] as String)));
    return result;
  }

  void addToRecentRecommendations(List<String> ids, {DateTime? timestamp}) {
    _cleanExpiredRecommendations();
    _recentRecipes.addAll(ids.map((id) => _RecentRecipe(id, time: timestamp ?? DateTime.now())));
  }

  void _cleanExpiredRecommendations() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    _recentRecipes.removeWhere((r) => r.time.isBefore(cutoff));
  }

  String describeTrend(TrendType trend, String typeName) {
    switch (trend) {
      case TrendType.stable:
        return '$typeName近期趋势稳定';
      case TrendType.rising:
        return '$typeName近期有上升趋势，建议关注';
      case TrendType.falling:
        return '$typeName近期有下降趋势';
      case TrendType.volatile:
        return '$typeName近期波动较大，建议规律测量';
      case TrendType.noData:
        return '$typeName数据不足，继续记录以查看趋势';
    }
  }
}

class _RecentRecipe {
  final String recipeId;
  final DateTime time;
  _RecentRecipe(this.recipeId, {DateTime? time}) : time = time ?? DateTime.now();
}