import 'package:flutter/material.dart';
import '../services/assessment_engine.dart';
import '../services/feedback_engine.dart';

class FeedbackDialog extends StatelessWidget {
  final AssessmentResult assessment;
  final TrendType trend;
  final String trendDescription;
  final List<Map<String, dynamic>> recipes;

  const FeedbackDialog({
    super.key,
    required this.assessment,
    required this.trend,
    required this.trendDescription,
    required this.recipes,
  });

  static Future<void> show(
    BuildContext context, {
    required AssessmentResult assessment,
    required TrendType trend,
    required String trendDescription,
    required List<Map<String, dynamic>> recipes,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => FeedbackDialog(
        assessment: assessment,
        trend: trend,
        trendDescription: trendDescription,
        recipes: recipes,
      ),
    );
  }

  Color get _levelColor {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return Colors.green;
      case AssessmentLevel.highNormal:
        return Colors.orange;
      case AssessmentLevel.high:
        return Colors.red;
      case AssessmentLevel.low:
        return Colors.blue;
    }
  }

  IconData get _levelIcon {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return Icons.check_circle;
      case AssessmentLevel.highNormal:
        return Icons.info;
      case AssessmentLevel.high:
        return Icons.warning;
      case AssessmentLevel.low:
        return Icons.arrow_downward;
    }
  }

  String get _levelLabel {
    switch (assessment.level) {
      case AssessmentLevel.normal:
        return '正常';
      case AssessmentLevel.highNormal:
        return '正常高值';
      case AssessmentLevel.high:
        return '偏高';
      case AssessmentLevel.low:
        return '偏低';
    }
  }

  IconData get _trendIcon {
    switch (trend) {
      case TrendType.stable:
        return Icons.trending_flat;
      case TrendType.rising:
        return Icons.trending_up;
      case TrendType.falling:
        return Icons.trending_down;
      case TrendType.volatile:
        return Icons.swap_vert;
      case TrendType.noData:
        return Icons.trending_flat;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(_levelIcon, color: _levelColor, size: 32),
          const SizedBox(width: 10),
          Text(
            '健康反馈',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _levelColor),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAssessmentSection(),
            const SizedBox(height: 16),
            _buildTrendSection(),
            const SizedBox(height: 16),
            _buildRecipeSection(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('知道了', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }

  Widget _buildAssessmentSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _levelColor.withAlpha(25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _levelColor.withAlpha(76)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('评估：', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _levelColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(_levelLabel, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(assessment.message, style: const TextStyle(fontSize: 17)),
        ],
      ),
    );
  }

  Widget _buildTrendSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50]!,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(_trendIcon, size: 32, color: Colors.grey[700]),
          const SizedBox(width: 10),
          Expanded(
            child: Text(trendDescription, style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeSection() {
    if (recipes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('推荐食谱', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green[700])),
        const SizedBox(height: 8),
        ...recipes.map((r) => _buildRecipeItem(r)),
      ],
    );
  }

  Widget _buildRecipeItem(Map<String, dynamic> recipe) {
    final rawTags = recipe['tags'];
    final List<String> tags = rawTags is List ? rawTags.map((e) => e.toString()).toList() : [];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            recipe['name'] as String,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: tags.map((t) => Chip(
              label: Text(t, style: const TextStyle(fontSize: 12)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            )).toList(),
          ),
        ],
      ),
    );
  }
}