import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/food_log_provider.dart'; // Ensure the path to FoodLogProvider is correct

class NutriMatrixView extends StatelessWidget {
  const NutriMatrixView({super.key});

  // Helper function to format numbers: show 0 decimals for integers, 2 for doubles.
  String _fmt(num? v) {
    if (v == null) return '-';
    if (v is double && v.isNaN) return '-';
    return v.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '');
  }

  // Formats a nutrient value with its appropriate unit (g, mg, µg, kcal).
  String _formatValueWithUnit(String key, num? value) {
    if (value == null) return '-';
    // Convert units based on the nutrient key.
    if (key == 'vitamin_a') return '${_fmt(value * 1000000)} µg';
    if (['sodium', 'potassium', 'calcium', 'iron', 'vitamin_c'].contains(key)) return '${_fmt(value * 1000)} mg';
    if (key == 'kcal') return '${_fmt(value)} kcal';
    return '${_fmt(value)} g'; // Default to grams.
  }

  // Capitalizes the first letter of a string.
  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  // Shows a dialog with the complete list of all nutrients and phytochemicals for the day.
  void _showAllTotalsDialog(
    BuildContext context,
    Map<String, double> totalNutrients,
    List<String> allNutrientKeys,
    List<MapEntry<String, double>> allCompounds,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text("Today's Nutrition Summary"), // Translated from Chinese
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Main Nutrients', style: TextStyle(fontWeight: FontWeight.bold)), // Translated
                  const Divider(),
                  // Create a list of all nutrients.
                  ...allNutrientKeys.map((key) {
                    final value = totalNutrients[key] ?? 0.0;
                    final title = _capitalize(key.replaceAll('_', ' '));
                    final formattedValue = _formatValueWithUnit(key, value);
                    return ListTile(
                      dense: true,
                      title: Text(title),
                      trailing: Text(formattedValue, style: const TextStyle(fontWeight: FontWeight.w500)),
                    );
                  }),
                  // If there are phytochemicals, display them.
                  if (allCompounds.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text('Phytochemicals', style: TextStyle(fontWeight: FontWeight.bold)), // Translated
                    const Divider(),
                    ...allCompounds.map((compound) {
                      return ListTile(
                        dense: true,
                        title: Text(compound.key),
                        trailing: Text('${_fmt(compound.value)} mg', style: const TextStyle(fontWeight: FontWeight.w500)),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Close'), // Translated
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use a Consumer to listen for changes in FoodLogProvider.
    return Consumer<FoodLogProvider>(
      builder: (context, foodProvider, child) {
        // Handle loading and error states.
        if (foodProvider.status == LoadStatus.loading || foodProvider.status == LoadStatus.initial) {
          return const Center(child: CircularProgressIndicator());
        }
        if (foodProvider.status == LoadStatus.error) {
          return Center(child: Text(foodProvider.error ?? 'An unknown error occurred', style: const TextStyle(color: Colors.red)));
        }

        final foodLogs = foodProvider.foodLogs;
        final goals = foodProvider.goals;

        // --- Data Processing: Calculate Totals ---

        // 1. Calculate total nutrients by summing up values from all food logs.
        final Map<String, double> totalNutrients = {};
        for (var log in foodLogs) {
          log.nutrients.forEach((key, value) {
            if (value != null) {
              totalNutrients.update(key, (sum) => sum + value, ifAbsent: () => value.toDouble());
            }
          });
        }

        // 2. Calculate total phytochemicals by summing up values from all food logs.
        final Map<String, double> totalCompounds = {};
        for (var log in foodLogs) {
          if (log.compounds != null) {
            for (var compound in log.compounds!) {
              final name = compound['compound'] as String?;
              final valueMg = compound['mg_per_100g_mg'] ?? compound['mg'] as num? ?? 0.0;
              if (name != null && valueMg >= 0) {
                totalCompounds.update(name, (sum) => sum + valueMg, ifAbsent: () => valueMg.toDouble());
              }
            }
          }
        }

        // 3. Sort nutrients to show the most important ones first.
        const priorityOrder = ['kcal', 'protein', 'fat', 'carbs', 'fiber', 'sugar'];
        final sortedNutrientKeys = totalNutrients.keys.toList()
          ..sort((a, b) {
            int indexA = priorityOrder.indexOf(a);
            int indexB = priorityOrder.indexOf(b);
            if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
            if (indexA != -1) return -1;
            if (indexB != -1) return 1;
            return a.compareTo(b);
          });
        // Take the top 6 nutrients to display in the grid.
        final topNutrientKeys = sortedNutrientKeys.take(6).toList();

        // 4. Sort phytochemicals from highest to lowest value.
        final sortedCompounds = totalCompounds.entries.where((entry) {
          return entry.value >= 0.05; 
        }).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        // Take the top 4 phytochemicals to display in the grid.
        final topCompounds = sortedCompounds.take(4).toList();

        // --- UI Building ---
        return Scaffold(
          backgroundColor: Colors.grey[50],
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            children: [
              const SizedBox(height: 16),
              const Center(child: Text('Your Daily Nutrient & Phytochemical Matrix', style: TextStyle(color: Colors.grey))), // Translated
              const SizedBox(height: 24),
              _buildSectionTitle('Main Nutrients'), // Translated
              const SizedBox(height: 16),
              // If no food is logged, show an empty state card.
              if (foodLogs.isEmpty)
                _buildEmptyState()
              // Otherwise, build the grid for nutrients.
              else
                GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 160, 
                  ),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: topNutrientKeys.length,
                  itemBuilder: (context, index) {
                    final key = topNutrientKeys[index];
                    final title = _capitalize(key.replaceAll('_', ' '));
                    final currentValue = totalNutrients[key] ?? 0.0;
                    final goalValue = goals[key] ?? 0.0;
                    String unit = 'g';
                    if (['sodium', 'potassium', 'calcium', 'iron', 'vitamin_c'].contains(key)) unit = 'mg';
                    if (key == 'vitamin_a') unit = 'µg';
                    if (key == 'kcal') unit = 'kcal';
                    return NutrientProgressCard(
                      title: title,
                      currentValue: currentValue,
                      goalValue: goalValue,
                      unit: unit,
                    );
                  },
                ),
              const SizedBox(height: 24),
              _buildSectionTitle('Phytochemicals'), // Translated
              const SizedBox(height: 16),
              if (foodLogs.isEmpty || topCompounds.isEmpty)
                _buildEmptyState()
              else
                GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.9,
                  ),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: topCompounds.length,
                  itemBuilder: (context, index) {
                    final compound = topCompounds[index];
                    return NutrientTotalCard(
                      title: compound.key,
                      currentValue: compound.value,
                      unit: 'mg',
                    );
                  },
                ),
              const SizedBox(height: 24),
              // Show the summary button only if there are logs.
              if (foodLogs.isNotEmpty)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    foregroundColor: Colors.black87,
                    side: BorderSide(color: Colors.grey.shade400),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _showAllTotalsDialog(context, totalNutrients, sortedNutrientKeys, sortedCompounds),
                  child: const Text('View Full Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)), // Translated
                ),
              const SizedBox(height: 24),
              const Center(child: Text('Data Source: FoodDB.ca, Phenol-Explorer.eu', style: TextStyle(color: Colors.grey, fontSize: 10))), // Translated
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  // Helper to convert raw values for display (e.g., g to mg/µg).
  double _getDisplayValue(String key, double rawValue) {
    if (key == 'vitamin_a') return rawValue * 1000000;
    if (['sodium', 'potassium', 'calcium', 'iron', 'vitamin_c'].contains(key)) return rawValue * 1000;
    return rawValue;
  }

  // A simple helper widget for building section titles.
  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87));
  }

  // Builds the card shown when no food has been logged.
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(16),
      height: 100,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Center(
        child: Text(
          'Add food to see your daily summary here', // Translated
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ),
    );
  }
}

// A reusable card widget to display a total nutrient value.
class NutrientTotalCard extends StatelessWidget {
  final String title;
  final double currentValue;
  final String unit;

  const NutrientTotalCard({
    super.key,
    required this.title,
    required this.currentValue,
    this.unit = 'g',
  });

  // Formats numbers with 1 decimal place, unless it's a whole number.
  String _fmt(num v) => v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18, color: Colors.grey.shade800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _fmt(currentValue),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 2),
                child: Text(unit, style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class NutrientProgressCard extends StatelessWidget {
  final String title;
  final double currentValue;
  final double goalValue;
  final String unit;

  const NutrientProgressCard({
    super.key,
    required this.title,
    required this.currentValue,
    required this.goalValue,
    this.unit = 'g',
  });

  // whole number
  String _fmt(num v) => v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    // calculate progress in percentage
    final double rawProgress = goalValue > 0 ? (currentValue / goalValue) : 0.0;
    final double displayProgress = rawProgress.clamp(0.0, 1.0);
    final int percentage = (rawProgress * 100).round();
    
    Color progressBarColor;
    Color percentageTextColor;
    if (rawProgress > 1.0) { 
      progressBarColor = Colors.red;
      percentageTextColor = Colors.red.shade700;
    } else {
      progressBarColor = Colors.green;
      percentageTextColor = Colors.green.shade700;
    }

    return Container(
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
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const Spacer(),
          // current data / target data
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 22, color: Colors.black, fontWeight: FontWeight.w600),
              children: [
                TextSpan(text: _fmt(currentValue)),
                TextSpan(
                  text: ' / ${_fmt(goalValue)}$unit',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600, fontWeight: FontWeight.normal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // visualize progress
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: displayProgress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(progressBarColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$percentage% of target',
            style: TextStyle(fontSize: 12, color: percentageTextColor, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}