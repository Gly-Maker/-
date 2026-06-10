import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthAdviceCard extends StatefulWidget {
  const HealthAdviceCard({super.key});

  @override
  State<HealthAdviceCard> createState() => _HealthAdviceCardState();

  static Future<void> save(String advice, String? recipeName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_health_advice', advice);
    if (recipeName != null) {
      await prefs.setString('last_recipe_name', recipeName);
    } else {
      await prefs.remove('last_recipe_name');
    }
  }
}

class _HealthAdviceCardState extends State<HealthAdviceCard> {
  String? _lastAdvice;
  String? _lastRecipe;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _lastAdvice = prefs.getString('last_health_advice');
      _lastRecipe = prefs.getString('last_recipe_name');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_lastAdvice == null) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb, color: Colors.amber, size: 28),
                const SizedBox(width: 8),
                const Text('健康建议', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            Text(_lastAdvice!, style: const TextStyle(fontSize: 17)),
            if (_lastRecipe != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.restaurant, size: 20, color: Colors.green[700]),
                    const SizedBox(width: 6),
                    Text('推荐：$_lastRecipe', style: TextStyle(fontSize: 16, color: Colors.green[700])),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}