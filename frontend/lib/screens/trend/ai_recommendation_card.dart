import 'package:flutter/material.dart';
import 'package:food_science_app/services/food_api_service.dart';
import 'package:provider/provider.dart';
import 'package:food_science_app/providers/meal_plan_provider.dart'; 

/// A controller widget for displaying AI-generated meal recommendations.
/// It fetches recommendations and manages their display state.
class AiRecommendationController extends StatefulWidget {
  const AiRecommendationController({super.key});

  @override
  State<AiRecommendationController> createState() => _AiRecommendationControllerState();
}

class _AiRecommendationControllerState extends State<AiRecommendationController> 
  with AutomaticKeepAliveClientMixin<AiRecommendationController> {
  final _apiService = FoodApiService();
  bool _isFetching = false;
  Map<String, dynamic>? _recommendationData;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (_recommendationData == null && !_isFetching) { 
        _fetchRecommendations(); 
    }
  }
  
  // Fetches personalized meal recommendations from the backend API.
  Future<void> _fetchRecommendations() async {
    if (_isFetching) return;
    setState(() => _isFetching = true);

    try {
      final recommendations = await _apiService.getRecommendations(days: 7);
      if (!mounted) return;
      setState(() {
        _recommendationData = recommendations;
        _isFetching = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to get recommendations: $e')),
      );
      setState(() { 
        _recommendationData = null; 
        _isFetching = false;
      });
    }
  }

  // A function to remove a specific recommendation from the list.
  void _removeRecommendation(Map<String, dynamic> recommendationToRemove) {
    if (_recommendationData == null) return;
    
    final result = _recommendationData!['result'] as Map<String, dynamic>?;
    if (result == null) return;
    final recommendations = result['recommendations'] as List<dynamic>? ?? [];

    setState(() {
      // (recommendations as List).remove(recommendationToRemove);
      (result['recommendations'] as List<dynamic>).remove(recommendationToRemove);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isFetching) {
      return const Center(child: CircularProgressIndicator());
    } else if (_recommendationData != null) {
      final result = _recommendationData!['result'] as Map<String, dynamic>?;
      if (result == null) return const Text('No valid recommendation data found.');

      final summary = result['summary'] as String? ?? 'No summary available.';
      final recommendations = result['recommendations'] as List<dynamic>? ?? [];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AiSummaryCard(summary: summary),
          const SizedBox(height: 24),
         MealSuggestionsList(
            recommendations: recommendations,
            onRemove: _removeRecommendation,
          ),
        ],
      );
    } else {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.refresh),
          label: const Text('Retry Recommendations'),
          onPressed: _fetchRecommendations,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
  }
}

// A card widget to display a summary insight from the AI.
class AiSummaryCard extends StatelessWidget {
  final String summary;
  const AiSummaryCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'AI Insight',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              //const SizedBox(height: 8),
              Text(summary, style: const TextStyle(height: 1.5, color: Colors.black87, fontSize: 16)),
            ],
          ),
        ),
      ],
    );
  }
}

// Displays a list of individual meal recommendation cards.
class MealSuggestionsList extends StatelessWidget {
  final List<dynamic> recommendations;
  final Function(Map<String, dynamic>) onRemove;
  const MealSuggestionsList({
    super.key, 
    required this.recommendations,
    required this.onRemove,
    });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Personalized Recommendations',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            ),
        ),
        const SizedBox(height: 12),
        if (recommendations.isEmpty)
          const Text('No meal suggestions available.')
        else
          ...recommendations.map((rec) {
            // Extract specific fields for display
            final r = rec as Map<String, dynamic>;
            final meal = (r['meal'] as String? ?? 'Meal');
            final items = r['items'] as List<dynamic>? ?? [];
            final rationale = r['rationale'] as String? ?? '';
            // Assign card color based on recommendation title
            final MaterialColor cardColor;
            if (meal.toLowerCase() == 'breakfast') {
              cardColor = Colors.orange;
            } else if (meal.toLowerCase() == 'lunch') {
              cardColor = Colors.green;
            } else {
              cardColor = Colors.blue;
            }

            return MealSuggestionCard(
              meal: meal,
              items: items,
              rationale: rationale,
              color: cardColor,
              onSnooze: () => onRemove(rec),
            );
          }),
      ],
    );
  }
}

// Displays details for a single AI meal recommendation, including add/ignore actions.
class MealSuggestionCard extends StatelessWidget {
  final String meal;
  final List<dynamic> items;
  final String rationale;
  final MaterialColor color;
  final VoidCallback onSnooze;

  const MealSuggestionCard({
    super.key,
    required this.meal,
    required this.items,
    required this.rationale,
    this.color = Colors.grey,
    required this.onSnooze,
  });

  @override
  Widget build(BuildContext context) {
    // Format the list of suggested food items into a single display string.
    final itemsText = items.map((item) {
      final i = item as Map<String, dynamic>;
      return "${i['name']} (${i['grams']}g)";
    }).join(', ');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(
            color: color,
            width: 6,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            meal.toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: color.shade700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            itemsText,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(
            rationale,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade700, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onSnooze,
                child: Text('Snooze', style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
              final newMeal = PlannedMeal(
                meal: meal,
                items: items,
                rationale: rationale,
                color: color,
              );

              Provider.of<MealPlanProvider>(context, listen: false)
                  .addMeal(newMeal);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${meal.toUpperCase()} added to your plan!'),
                  backgroundColor: color.shade700,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                child: const Text('Add to Today'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}