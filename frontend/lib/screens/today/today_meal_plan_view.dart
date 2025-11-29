import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:food_science_app/providers/meal_plan_provider.dart'; 

// A page that displays the user's daily meal plan.
// It listens to data from the MealPlanProvider.
class TodayMealPlanView extends StatelessWidget {
  const TodayMealPlanView({super.key});

  @override
  Widget build(BuildContext context) {
    // Listen to the MealPlanProvider.
    // widget to rebuild when notifyListeners() is called.
    final mealProvider = Provider.of<MealPlanProvider>(context);
    final plannedMeals = mealProvider.plannedMeals;

    // Handle the empty state.
    if (plannedMeals.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.menu_book, size: 80, color: Colors.grey[300]),
              const SizedBox(height: 24),
              Text(
                'Your Plan is Empty',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Go to the "Trend" tab and find "AI Recommendation" to add suggestions to your plan for today.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Display the list of added meals.
    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: plannedMeals.length,
      itemBuilder: (context, index) {
        final meal = plannedMeals[index];
        // We can reuse a similar card style.
        return PlannedMealCard(
          meal: meal,
          onRemove: () {
            // Call the provider's remove method when the button is pressed.
            mealProvider.removeMeal(meal.id);
          },
        );
      },
    );
  }
}


// A card widget that displays a single *added* meal.
class PlannedMealCard extends StatelessWidget {
  // The data for the meal to display.
  final PlannedMeal meal;
  final VoidCallback onRemove;

  const PlannedMealCard({
    super.key,
    required this.meal,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    // Format the list of suggested food items into a single display string.
    final itemsText = meal.items.map((item) {
      final i = item as Map<String, dynamic>;
      return "${i['name']} (${i['grams']}g)";
    }).join(', ');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      // Card styling with white background, rounded corners, and a shadow.
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        // Add a colored left border based on the meal's assigned color.
        border: Border(
          left: BorderSide(
            color: meal.color,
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
            meal.meal.toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: meal.color.shade700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          // Display the formatted list of food items.
          Text(
            itemsText,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          // Display the AI's rationale for this meal.
          Text(
            meal.rationale,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade700, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // "Remove" button.
              TextButton.icon(
                onPressed: onRemove,
                icon: Icon(Icons.delete_outline, color: Colors.red[400]),
                label: Text(
                  'Remove',
                  style: TextStyle(fontSize: 16, color: Colors.red[400], fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}