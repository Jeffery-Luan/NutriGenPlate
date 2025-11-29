import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'result_screen.dart';
import '../services/food_api_service.dart';

/// A screen for users to manually input food name and weight to get nutritional analysis.
class ManualInputScreen extends StatefulWidget {
  const ManualInputScreen({super.key});

  @override
  State<ManualInputScreen> createState() => _ManualInputScreenState();
}

class _ManualInputScreenState extends State<ManualInputScreen> {
  final _foodCtrl = TextEditingController(); // Controller for food name input
  final _gramsCtrl = TextEditingController(); // Controller for grams input

  final _apiService = FoodApiService(); // API service instance for network requests

  bool _isLoading = false; // State to manage loading indicator on the button

  @override
  void dispose() {
    _foodCtrl.dispose();
    _gramsCtrl.dispose();
    super.dispose();
  }

  /// Handles the analysis process when the "Analyze" button is pressed.
  /// Fetches nutrition and compound data, then navigates to the ResultScreen.
  Future<void> _analyze() async {
    if (_isLoading) return; // Prevent multiple submissions

    final foodName = _foodCtrl.text.trim();
    if (foodName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a food name')),
      );
      return;
    }

    final parsedGrams = double.tryParse(_gramsCtrl.text.trim());
    // Default to 100g if input is invalid or empty
    final grams = (parsedGrams == null || parsedGrams <= 0) ? 100 : parsedGrams.toInt();

    setState(() => _isLoading = true); // Show loading indicator

    try {
      // Fetch nutrition and compound data concurrently
      final results = await Future.wait([
        _apiService.searchPlantNutrition(foodName, grams: grams),
        _apiService.searchPlantCompounds(foodName, grams: grams),
      ]);

      final nutritionData = results[0];
      final compoundsData = results[1];

      // Extract and validate nutrition items
      final nutritionItems = nutritionData['items'] as List?;
      if (nutritionItems == null || nutritionItems.isEmpty) {
        throw Exception('No nutrition data found for "$foodName".');
      }

      // Find the best nutrient data (e.g., with valid kcal)
      final bestNutrientData = nutritionItems.firstWhere(
        (item) {
          final nutrients = item['nutrients_for_grams'] as Map<String, dynamic>?;
          final kcal = nutrients?['kcal'] as num?;
          return kcal != null && kcal > 0;
        },
        orElse: () => nutritionItems.first, // Fallback to the first item
      ) as Map<String, dynamic>;

      if (bestNutrientData['nutrients_for_grams'] is Map) {
        (bestNutrientData['nutrients_for_grams'] as Map<String, dynamic>)['grams'] = grams.toDouble();
      }

      // Assemble final data structure for ResultScreen
      final Map<String, dynamic> finalResult = {
        ...bestNutrientData,
        'plant_compounds': compoundsData,
        'source': 'manual', // Indicate data source
      };

      // Navigate to ResultScreen with the compiled data
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => ResultScreen(data: finalResult)),
        );
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: Could not find data for "$foodName". Please try another food.')),
        );
      }
      debugPrint("Analysis failed: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false); // Hide loading indicator
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true, 
      appBar: AppBar(
        title: Text(
          'Manual Food Entry',
          style: theme.textTheme.headlineSmall?.copyWith( 
            fontWeight: FontWeight.bold,
            color: Colors.black87, 
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white, 
        elevation: 1, 
        iconTheme: const IconThemeData(color: Colors.black54), 
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(), 
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Food Name',
                  style: theme.textTheme.titleMedium?.copyWith( 
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _foodCtrl,
                  decoration: InputDecoration(
                    hintText: 'e.g. avocado, broccoli',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.grey, width: 1.0),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.green, width: 2.0),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  ),
                ),

                const SizedBox(height: 24), 

                Text(
                  'Weight (grams)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: 160,
                  child: TextField(
                    controller: _gramsCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,1}')),
                    ],
                    decoration: InputDecoration(
                      hintText: 'e.g. 100',
                      suffixText: 'g',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.grey, width: 1.0),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.green, width: 2.0),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    ),
                    onSubmitted: (_) => _analyze(),
                  ),
                ),

                const SizedBox(height: 40),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _analyze,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green, 
                      foregroundColor: Colors.white, 
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: theme.textTheme.titleMedium?.copyWith( 
                        fontWeight: FontWeight.bold,
                        color: Colors.white, 
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                          )
                        : const Text('Analyze'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}