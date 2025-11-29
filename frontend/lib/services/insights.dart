import 'package:flutter/material.dart';

/// ===== Models =====
class AiInsight {
  final IconData icon;
  final Color color;
  final String title;   
  final String note;    

  AiInsight({
    required this.icon,
    required this.color,
    required this.title,
    required this.note,
  });
}

class Recommendation {
  final String title;
  final String why;
  final String tryThis;
  final String impact;

  Recommendation({
    required this.title,
    required this.why,
    required this.tryThis,
    required this.impact,
  });
}

/// ===== Repo interface =====
abstract class InsightsRepo {
  Future<List<AiInsight>> fetchInsights({required DateTime day});
  Future<List<Recommendation>> fetchRecommendations({required DateTime day});
}

/// ===== Mock acheive =====
class MockInsightsRepo implements InsightsRepo {
  @override
  Future<List<AiInsight>> fetchInsights({required DateTime day}) async {
    await Future.delayed(const Duration(milliseconds: 350)); // 模拟网络
    return [
      AiInsight(
        icon: Icons.trending_up_rounded,
        color: Colors.indigo,
        title: 'Protein Intake Improving',
        note: '+15% over last 7 days',
      ),
      AiInsight(
        icon: Icons.eco_rounded,
        color: Colors.green,
        title: 'Fiber Intake Below Target',
        note: 'Reached only 40% of daily goal',
      ),
      AiInsight(
        icon: Icons.check_circle_rounded,
        color: Colors.teal,
        title: 'Consistent Eating Pattern',
        note: 'Steady caloric intake maintained',
      ),
    ];
  }

  @override
  Future<List<Recommendation>> fetchRecommendations({required DateTime day}) async {
    await Future.delayed(const Duration(milliseconds: 350));
    return [
      Recommendation(
        title: 'Add 25g Protein today',
        why: '7-day avg 92g vs goal 120g (-23%)',
        tryThis: 'Greek yogurt 170g (+17g) · Eggs ×2 (+12g) · Tofu 150g (+15g)',
        impact: 'Satiety ↑, better recovery',
      ),
      Recommendation(
        title: 'Hit 25g Fiber',
        why: 'Avg 14g vs goal 25g',
        tryThis: 'Oats 40g (+4g) · Apple 1 (+4g) · Lentils 100g (+8g)',
        impact: 'Digestive health, steadier energy',
      ),
      Recommendation(
        title: 'Keep Calories steady',
        why: 'Weekend spikes vs weekday avg',
        tryThis: 'Swap soda → water · Add nuts for satiety · Plan an evening snack',
        impact: 'Even energy, fewer cravings',
      ),
    ];
  }
}
