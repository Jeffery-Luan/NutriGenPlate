import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/food_log_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FoodLogView extends StatefulWidget {
  const FoodLogView({super.key});

  @override
  State<FoodLogView> createState() => _FoodLogViewState();
}

class _FoodLogViewState extends State<FoodLogView> {
  // Fetch logs when the widget is first built.
  @override
  void initState() {
    super.initState();
    // Use addPostFrameCallback to ensure the context is available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final foodProvider = Provider.of<FoodLogProvider>(context, listen: false);
      // Fetch data only if it's the initial load or if there was a previous error.
      if (foodProvider.status == LoadStatus.initial || foodProvider.status == LoadStatus.error) {
        foodProvider.fetchAndSetLogs();
      }
    });
  }

  // Helper function to format numbers: show 0 decimals for integers, 2 for doubles.
  String _fmt(num? v) {
    if (v == null) return '-';
    if (v is double && v.isNaN) return '-';
    return (v % 1 == 0) ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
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

  @override
  Widget build(BuildContext context) {
    // Use a Consumer to listen for changes in FoodLogProvider and rebuild the UI.
    return Consumer<FoodLogProvider>(
      builder: (context, foodProvider, child) {
        // Show a loading indicator while data is being fetched.
        if (foodProvider.status == LoadStatus.loading || foodProvider.status == LoadStatus.initial) {
          return const Center(child: CircularProgressIndicator());
        }
        // Show an error message if fetching failed.
        if (foodProvider.error != null) {
          return Center(child: Text(foodProvider.error!));
        }
        // Get the list of food logs from the provider.
        final foodLogs = foodProvider.foodLogs;

        // Main UI for the food log view.
        return Scaffold(
          backgroundColor: Colors.grey[50],
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            children: [
              const SizedBox(height: 16),
              // Display a summary card at the top.
              _buildDailyOverviewCard(foodLogs.length),
              const SizedBox(height: 24),
              // If there are no logs, show a helpful message.
              if (foodLogs.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 48.0),
                    child: Text(
                      'No food logged yet.\nTry scanning something!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ),
                )
              // Otherwise, display the list of logged items.
              else
                ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true, // Important for nested ListViews.
                  physics: const NeverScrollableScrollPhysics(), // The parent ListView handles scrolling.
                  itemCount: foodLogs.length,
                  itemBuilder: (context, index) {
                    // Reverse the index to show the most recent logs first.
                    final reversedIndex = foodLogs.length - 1 - index;
                    final log = foodLogs[reversedIndex];
                    return _buildLogItem(context, log, reversedIndex + 1);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  // Builds the green summary card at the top of the screen.
  Widget _buildDailyOverviewCard(int itemCount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: Colors.green[700]),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Daily Overview',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green[800]),
              ),
              Text(
                "You've logged $itemCount food items today",
                style: TextStyle(color: Colors.green[700]),
              ),
            ],
          )
        ],
      ),
    );
  }

  // Builds a complete log entry, including item info, nutrients, and phytochemicals.
  Widget _buildLogItem(BuildContext context, FoodLog log, int itemNumber) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header for the log item with timestamp and delete button.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Item $itemNumber | ${DateFormat('HH:mm').format(log.timestamp)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              TextButton(
                onPressed: () => _showDeleteConfirmationDialog(context, log),
                child: Text('Delete', style: TextStyle(color: Colors.red[700])),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Main information card (food name, weight).
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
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
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(log.name.toTitleCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('Weight: ${_fmt(log.weight)}g'),
                    ],
                  ),
                ),
                // Button to show all detailed data in a dialog.
                TextButton(
                  onPressed: () => _showAllDataDialog(context, log),
                  child: const Text('Detailed nutrients'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Nutrient information card.
          _buildNutritionCard(log),
          // Phytochemicals card, only shown if data exists.
          if (log.compounds != null && log.compounds!.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildCompoundsCard(context, log.compounds!),
          ],
        ],
      ),
    );
  }

  // Builds the card displaying the top 6 main nutrients.
  Widget _buildNutritionCard(FoodLog log) {
    const priorityOrder = ['kcal', 'protein', 'fat', 'carbs', 'fiber', 'sugar'];
    final Map<String, dynamic> validNutrients = Map.from(log.nutrients)..removeWhere((key, value) => value == null);

    final sortedKeys = validNutrients.keys.toList()
      ..sort((a, b) {
        int indexA = priorityOrder.indexOf(a);
        int indexB = priorityOrder.indexOf(b);
        if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
        if (indexA != -1) return -1;
        if (indexB != -1) return 1;
        return a.compareTo(b);
      });
    final topKeys = sortedKeys.take(6);

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Main Nutrients', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            // First row of nutrients.
            if (topKeys.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: topKeys.take(3).map((key) {
                  final value = log.nutrients[key];
                  return _buildNutrientCell(_formatValueWithUnit(key, value), key);
                }).toList(),
              ),
            // Second row of nutrients, if available.
            if (topKeys.length > 3) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: topKeys.skip(3).take(3).map((key) {
                  final value = log.nutrients[key];
                  return _buildNutrientCell(_formatValueWithUnit(key, value), key);
                }).toList(),
              ),
            ]
          ],
        ),
      ),
    );
  }

  // Builds the card displaying the top 3 phytochemicals.
  Widget _buildCompoundsCard(BuildContext context, List<Map<String, dynamic>> compounds) {
    // 1. De-duplicate and sort compounds by value.
    final uniqueCompounds = <String, Map<String, dynamic>>{};
    for (var compound in compounds) {
      final name = compound['compound'] as String?;
      if (name != null && name.isNotEmpty) {
        final currentVal = compound['mg_for_grams'] ?? compound['mg'];
        final existingVal = uniqueCompounds[name]?['mg_for_grams'] ?? uniqueCompounds[name]?['mg'] ?? 0;
        
        if (!uniqueCompounds.containsKey(name) || (currentVal as num? ?? 0) > (existingVal as num? ?? 0) ) {
          uniqueCompounds[name] = compound;
        }
      }
    }
    final sortedList = uniqueCompounds.values.where((c) {
      final value = (c['mg_for_grams'] ?? c['mg']) as num? ?? 0.0;
      return value >= 0.05;
    }).toList()
      ..sort((a, b) {
        final valA = (a['mg_for_grams'] ?? a['mg']) as num? ?? 0;
        final valB = (b['mg_for_grams'] ?? b['mg']) as num? ?? 0;
        return valB.compareTo(valA);
      });
      
    // 2. Take only the top 3 compounds to display.
    final topCompounds = sortedList.take(3).toList();

    if (topCompounds.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Phytochemicals', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            // Display the top compounds in a single row.
            if (topCompounds.isNotEmpty)
              Row(
                children: [
                  ...topCompounds.map((c) {
                    final name = c['compound'] as String? ?? 'N/A';
                    final value = c['mg_for_grams'] ?? c['mg'];
                    return _buildNutrientCell('${_fmt(value)} mg', name);
                  }),
                  // empty box
                  for (int i = 0; i < (3 - topCompounds.length); i++)
                    Expanded(child: SizedBox()),
                ]
              ),
          ],
        ),
      ),
    );
  }

  // Builds a single cell for a nutrient/compound (value + label).
  Widget _buildNutrientCell(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 15),
            maxLines: 2, // Allow label to wrap to a second line if needed.
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // Shows a dialog with the complete list of all nutrients and phytochemicals.
  void _showAllDataDialog(BuildContext context, FoodLog log) {
    // Prepare nutrient data for the dialog.
    final sortedNutrientKeys = log.nutrients.keys.toList()..sort();
    
    // Prepare de-duplicated and sorted phytochemical data for the dialog.
    final uniqueCompounds = <String, Map<String, dynamic>>{};
    if (log.compounds != null) {
      for (var compound in log.compounds!) {
        final name = compound['compound'] as String?;
        if (name != null && name.isNotEmpty) {
          if (!uniqueCompounds.containsKey(name) || (uniqueCompounds[name]!['mg'] as num? ?? 0) < (compound['mg'] as num? ?? 0)) {
            uniqueCompounds[name] = compound;
          }
        }
      }
    }
    final sortedCompounds = uniqueCompounds.values.where((c) {
      final value = (c['mg_per_100g_mg'] ?? c['mg']) as num? ?? 0.0;
      return value >= 0.05;
    }).toList()
      ..sort((a, b) => (b['mg_for_grams'] ?? b['mg'] as num? ?? 0).compareTo(a['mg_for_grams'] ?? a['mg'] as num? ?? 0));

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Full nutrients'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Main Nutrients', style: TextStyle(fontWeight: FontWeight.bold)),
                  const Divider(),
                  ...sortedNutrientKeys.map((key) {
                    final value = log.nutrients[key];
                    return ListTile(
                      dense: true,
                      title: Text(key),
                      trailing: Text(_formatValueWithUnit(key, value)),
                    );
                  }),
                  if (sortedCompounds.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text('Phytochemicals', style: TextStyle(fontWeight: FontWeight.bold)),
                    const Divider(),
                    ...sortedCompounds.map((compound) {
                      final name = compound['compound'] as String? ?? 'N/A';
                      final value = compound['mg_for_grams'] ?? compound['mg'];
                      return ListTile(
                        dense: true,
                        title: Text(name),
                        trailing: Text('${_fmt(value)} mg'),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Close'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  // Shows a confirmation dialog before deleting a log item.
  void _showDeleteConfirmationDialog(BuildContext context, FoodLog log) {
    showDialog(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text('Are you sure you want to delete the log for "${log.name}"? This action cannot be undone.'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            TextButton(
              child: Text('Delete', style: TextStyle(color: Colors.red[700])),
              onPressed: () async {
                Navigator.of(ctx).pop(); // Close the dialog first.
                try {
                  // Call the delete method from the provider.
                  await Provider.of<FoodLogProvider>(context, listen: false).deleteLog(log);
                } catch (e) {
                  // If deletion fails, show a snackbar with an error message.
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Deletion failed. Please check your connection.'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }
}

// Helper extension to convert a string to Title Case
extension StringCasingExtension on String {
  String toTitleCase() {
    if (isEmpty) return '';
    return '${this[0].toUpperCase()}${substring(1).toLowerCase()}';
  }
}