import 'package:flutter/material.dart';
// Import Firebase Auth for user authentication
import 'package:firebase_auth/firebase_auth.dart';

// Import services and providers
import '../services/food_api_service.dart';
import 'package:provider/provider.dart';
import '../providers/food_log_provider.dart';
import 'dart:math';

class ResultScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const ResultScreen({super.key, required this.data});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  // A state variable to manage the loading indicator on the button.
  bool _isLogging = false;

  // An instance of the service that communicates with the backend API.
  final FoodApiService _apiService = FoodApiService();

  // Handles the logic for adding the analysis result to the user's food log.
  Future<void> _onAddToLog() async {
    // Prevent multiple taps while an operation is in progress.
    if (_isLogging) return;

    setState(() => _isLogging = true);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      // If the user is not logged in, show an error and stop.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: User not logged in.'), backgroundColor: Colors.red),
        );
      }
      setState(() => _isLogging = false);
      return;
    }

    // --- Step 1: Create a temporary FoodLog object from the result data ---
    final forGrams = widget.data['nutrients_for_grams'] as Map<String, dynamic>? ?? {};
    final dish = widget.data['dish'] as Map<String, dynamic>? ?? {};
    // Create a temporary, unique ID. This allows us to roll back the change if the API call fails.
    final tempId = 'temp_${DateTime.now().toIso8601String()}${Random().nextInt(1000)}';
    
    final compoundsData = widget.data['plant_compounds'] as Map<String, dynamic>?;
    final compoundsList = compoundsData?['items'] as List<dynamic>?;
    final nutrients = Map<String, dynamic>.from(forGrams)..remove('grams');

    final newLog = FoodLog(
      id: tempId,
      name: dish['name'] ?? 'Unknown Food',
      weight: (forGrams['grams'] as num?)?.toDouble() ?? 0,
      timestamp: DateTime.now(),
      compounds: compoundsList?.whereType<Map<String, dynamic>>().toList(),
      nutrients: nutrients,
    );

    // --- Step 2: Add the log to the local state immediately for a responsive UI ---
    // `listen: false` is used because we are not listening for UI changes here.
    if (!mounted) return;
    Provider.of<FoodLogProvider>(context, listen: false).addLogLocally(newLog);

    // --- Step 3: Attempt to sync the new log to the cloud backend ---
    try {
      final source = widget.data['source'] as String? ?? 'manual';
      await _apiService.createFoodLog(
        dish: dish,
        grams: newLog.weight.toInt(),
        nutrients: nutrients,
        source: source,
        compounds: compoundsList,
      );

      // --- Success Feedback ---
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Successfully added to log!'),
            backgroundColor: Colors.green,
          ),
        );
        // Close the screen after showing the success message.
        Navigator.of(context).pop();
      }
    } catch (e) {
      // --- Failure Feedback ---
      debugPrint('Failed to add log to cloud: $e');

      // If the cloud sync fails, roll back the local change.
      if(mounted) {
        Provider.of<FoodLogProvider>(context, listen: false).removeLogById(tempId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save log: Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // --- Final Step: Reset loading state ---
      if (mounted) {
        setState(() => _isLogging = false);
      }
    }
  }
  
  // Helper function to format numbers: show 0 decimals for integers, 1 for doubles.
  String _fmt(num? v) {
    if (v == null) return '-';
    return v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);
  }
  
  // Formats a nutrient value with its appropriate unit (g, mg, µg, kcal).
  String _formatValueWithUnit(String key, num? value) {
    if (value == null) return '-';
    
    if (key == 'vitamin_a') {
      return '${_fmt(value * 1000000)} µg';
    }
    if (['sodium', 'potassium', 'calcium', 'iron', 'vitamin_c'].contains(key)) {
      return '${_fmt(value * 1000)} mg';
    }
    if (key == 'kcal') {
      return '${_fmt(value)} kcal';
    }
    return '${_fmt(value)} g';
  }

  @override
  Widget build(BuildContext context) {
    // Safely parse data from the widget, with fallbacks for null values.
    final dish = widget.data['dish'] as Map<String, dynamic>? ?? {};
    final forG = Map<String, dynamic>.from(widget.data['nutrients_for_grams'] as Map? ?? {});
    final grams = (forG['grams'] as num?) ?? 0;
    final compounds = widget.data['plant_compounds']?['items'] as List?;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Analysis Result'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120), // Extra bottom padding for the buttons.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card displaying the food name and weight.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.green.shade300, Colors.green.shade500],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withValues(alpha: 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${dish['name'] ?? 'Unknown Food'}'.toTitleCase(),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Weight: ${_fmt(grams)} g',
                    style: TextStyle(fontSize: 18, color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            // Section for nutritional data.
            _buildSectionTitle('Nutritional Breakdown'),
            _buildNutrientCard({...forG}..remove('grams')),
            
            // Section for phytochemicals, only shown if data exists.
            if (compounds != null && compounds.isNotEmpty) ...[
              const SizedBox(height: 32),
              _buildSectionTitle('Phytochemicals'),
              _buildCompoundsCard(compounds),
            ],
          ],
        ),
      ),
      // Bottom navigation bar with action buttons.
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            )
          ],
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          )
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isLogging ? null : () { Navigator.of(context).pop(); },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  foregroundColor: Colors.grey[700],
                  side: BorderSide(color: Colors.grey[300]!),
                ),
                child: const Text('Edit Result'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isLogging ? null : _onAddToLog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade400,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  elevation: 2,
                ),
                // Show a loading indicator or text based on the logging state.
                child: _isLogging
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Add to Log'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // A simple helper widget for building section titles.
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
    );
  }

  // Builds the white card that lists all nutrient values.
  Widget _buildNutrientCard(Map<String, dynamic> nutrients) {
    // 1. Filter out entries with null values.
    final validNutrients = Map<String, dynamic>.from(nutrients)
      ..removeWhere((key, value) => value == null);

    if (validNutrients.isEmpty) {
      return const Text('No nutrition data available.');
    }
    
    // 2. Sort keys to show macronutrients first, then micronutrients alphabetically.
    final allKeys = validNutrients.keys.toList();
    const priorityOrder = ['kcal', 'protein', 'fat', 'carbs'];

    final macroKeys = allKeys.where((key) => priorityOrder.contains(key)).toList();
    final microKeys = allKeys.where((key) => !priorityOrder.contains(key)).toList();

    macroKeys.sort((a, b) => priorityOrder.indexOf(a).compareTo(priorityOrder.indexOf(b)));
    microKeys.sort();

    final sortedKeys = [...macroKeys, ...microKeys];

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
      child: Column(
        children: sortedKeys.map((key) {
          final value = validNutrients[key] as num?;
          final isMacro = ['kcal', 'protein', 'fat', 'carbs'].contains(key);
          // Create a row for each nutrient.
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14.0, horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  key.replaceAll('_', ' ').toTitleCase(),
                  style: TextStyle(
                    fontWeight: isMacro ? FontWeight.bold : FontWeight.normal,
                    color: isMacro ? Colors.black87 : Colors.grey[700],
                    fontSize: 15,
                  ),
                ),
                Text(
                  _formatValueWithUnit(key, value),
                  style: TextStyle(
                    fontWeight: isMacro ? FontWeight.bold : FontWeight.w500,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // Builds the white card that lists all phytochemical values.
  Widget _buildCompoundsCard(List compounds) {
    // De-duplicate the list of compounds, keeping only unique names.
    final uniqueCompounds = <String, Map<String, dynamic>>{};
    for (var compound in compounds) {
      final item = compound as Map<String, dynamic>;
      final name = item['compound'] as String?;
      if (name != null && !uniqueCompounds.containsKey(name)) {
        uniqueCompounds[name] = item;
      }
    }
    final filteredList = uniqueCompounds.values.where((item) {
      final value = item['mg_for_grams'] as num?;
      return value != null && value >= 0.05;
    }).toList();

    // Sort the list from highest to lowest value.
    filteredList.sort((a, b) {
      final valA = a['mg_for_grams'] as num? ?? 0;
      final valB = b['mg_for_grams'] as num? ?? 0;
      return valB.compareTo(valA);
    });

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
      child: Column(
        children: filteredList.map((c) {
          final item = c;
          // Create a row for each compound.
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14.0, horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item['compound'] ?? 'N/A',
                    style: TextStyle(color: Colors.grey[700], fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${_fmt(item['mg_for_grams'])} mg',
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
                ),
              ],
            ),
          );
        }).toList(),
      ),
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