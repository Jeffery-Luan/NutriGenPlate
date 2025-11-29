import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/food_api_service.dart';

// Enum to represent the different data loading states.
enum LoadStatus { initial, loading, loaded, error }

/// A data model representing a single food log entry.
class FoodLog {
  final String id;
  final String name;
  final double weight;
  final DateTime timestamp;
  final List<Map<String, dynamic>>? compounds;
  final Map<String, dynamic> nutrients;
  

  FoodLog({
    required this.id,
    required this.name,
    required this.weight,
    required this.timestamp,
    required this.nutrients,
    this.compounds,
  });

  // Getters for convenient access to core nutrient values.
  double get calories => (nutrients['kcal'] as num?)?.toDouble() ?? 0.0;
  double get protein => (nutrients['protein'] as num?)?.toDouble() ?? 0.0;
  double get carbs => (nutrients['carbs'] as num?)?.toDouble() ?? 0.0;
  double get fat => (nutrients['fat'] as num?)?.toDouble() ?? 0.0;
  double get fiber => (nutrients['fiber'] as num?)?.toDouble() ?? 0.0;
  double get sodium => (nutrients['sodium'] as num?)?.toDouble() ?? 0.0;

  /// A factory constructor to create a FoodLog instance from a JSON map.
  factory FoodLog.fromJson(Map<String, dynamic> json) {
    final nutrients = json['nutrients'] as Map<String, dynamic>? ?? {};
    final dish = json['dish'] as Map<String, dynamic>? ?? {};
    
    // Parse the millisecond timestamp directly from the 'timestamp' field.
    // final timestampMs = json['timestamp'] as num?;
    // final DateTime timestamp = timestampMs != null 
    //   ? DateTime.fromMillisecondsSinceEpoch(timestampMs.toInt()) 
    //   : DateTime.now();
    final compoundsList = json['compounds'] as List<dynamic>?;

    final rawTs = json['timestamp']; 
    int? tsMs;
    if (rawTs is int) {
      tsMs = rawTs < 1000000000000 ? rawTs * 1000 : rawTs; 
    } else if (rawTs is num) {
    final v = rawTs.toInt();
    tsMs = v < 1000000000000 ? v * 1000 : v;
    }
    final DateTime timestamp = tsMs != null
        ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal()
        : DateTime.now();

    return FoodLog(
      id: json['id'] ?? DateTime.now().toIso8601String(), // Use the ID from the server.
      name: dish['name'] ?? 'Unknown Food',
      weight: (json['grams'] as num?)?.toDouble() ?? 0.0,
      timestamp: timestamp,
      compounds: compoundsList?.whereType<Map<String, dynamic>>().toList(),
      nutrients: nutrients,
    );
  }
}

/// A provider class that manages the state of the food logs list.
class FoodLogProvider with ChangeNotifier {
  // An instance of the API service to communicate with the backend.
  final FoodApiService _apiService = FoodApiService();
  
  // The private list of food logs.
  List<FoodLog> _foodLogs = [];

  // State management variables for loading status and error messages.
  LoadStatus _status = LoadStatus.initial;
  String? _errorMessage;

  // Public getters to allow other parts of the app to access the state.
  List<FoodLog> get foodLogs => _foodLogs;
  LoadStatus get status => _status;
  String? get error => _errorMessage;

  Map<String, double> _goals = {};
  Map<String, double> get goals => _goals;
  LoadStatus _goalStatus = LoadStatus.initial;
  LoadStatus get goalStatus => _goalStatus;

  /// Fetches today's food logs from the server and updates the state.
  Future<void> fetchAndSetLogs() async {
    // Prevent fetching if a load is already in progress.
    if (_status == LoadStatus.loading) return;

    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _foodLogs = await _apiService.getFoodLogsForToday();
      // Sort logs by timestamp after fetching.
      _foodLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      _status = LoadStatus.loaded;
    } catch(e) {
      _errorMessage = "Could not load data. Please try again later.";
      _foodLogs = [];
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  /// Adds a log to the local list for an optimistic UI update.
  void addLogLocally(FoodLog log) {
    _foodLogs.add(log);
    // Ensure the list remains sorted.
    _foodLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    // Set status to loaded to prevent unnecessary re-fetching.
    _status = LoadStatus.loaded;
    notifyListeners();
  }

  /// Replaces a temporary log with the real log data returned from the server.
  void replaceLog(String tempId, FoodLog realLog) {
    final index = _foodLogs.indexWhere((log) => log.id == tempId);
    if (index != -1) {
      _foodLogs[index] = realLog;
      _foodLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      notifyListeners();
    }
  }

  /// Removes a log from the local list, used for rolling back a failed API call.
  void removeLogById(String id) {
    _foodLogs.removeWhere((log) => log.id == id);
    notifyListeners();
  }

  /// Deletes a log with an optimistic update and rollback on failure.
  Future<void> deleteLog(FoodLog logToDelete) async {
    // 1. Back up the original index for potential rollback.
    final int originalIndex = _foodLogs.indexOf(logToDelete);
    if (originalIndex == -1) return; // Exit if the log is not found.

    // 2. Optimistically remove the log from the UI.
    removeLogById(logToDelete.id);

    try {
      // 3. Attempt to delete the log from the server.
      await _apiService.deleteFoodLog(logToDelete.id);
    } catch (e) {
      debugPrint('Deletion failed, rolling back: $e');
      // 4. If the API call fails, re-insert the log at its original position.
      _foodLogs.insert(originalIndex, logToDelete);
      notifyListeners();
      rethrow;
    }
  }

    /// Fetches the user's profile from Firebase and calculates their nutrition goals.
  Future<void> fetchAndSetGoals() async {
    _goalStatus = LoadStatus.loading;
    notifyListeners();
    
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint("User not logged in, cannot fetch goals.");
      _goalStatus = LoadStatus.error;
      notifyListeners();
      return;
    }

    debugPrint("FoodLogProvider: Attempting to fetch goals for user UID: ${user.uid}");

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

      String gender;
      double weightKg;
      double heightCm;
      int age;
      String activityLevel;
      double? targetWeightKg;

      if (doc.exists && doc.data() != null) {
        final profileData = doc.data()!;
        debugPrint("FoodLogProvider: User profile document found in Firestore.");

        // Attempt to read actual data, fall back to defaults if null/missing
        gender = profileData['sex'] as String? ?? 'male';
        weightKg = (profileData['weight'] as num?)?.toDouble() ?? 70.0;
        heightCm = (profileData['height'] as num?)?.toDouble() ?? 175.0;
        age = profileData['age'] as int? ?? 25;
        activityLevel = profileData['activityLevel'] as String? ?? 'moderate';
        targetWeightKg = (profileData['goal_weight'] as num?)?.toDouble();
        // [DEBUG] Print actual retrieved data
        debugPrint("FoodLogProvider: Retrieved Profile Data:");
        debugPrint("  Gender: $gender");
        debugPrint("  Weight (kg): $weightKg");
        debugPrint("  Height (cm): $heightCm");
        debugPrint("  Age: $age");
        debugPrint("  Activity Level: $activityLevel");
        debugPrint("  Target Weight (kg): ${targetWeightKg ?? 'Not set'}");

      } else {
        debugPrint("FoodLogProvider: User profile not found in Firestore for UID: ${user.uid}. Using default values.");
        // If profile doesn't exist, use default values for calculation.
        gender = 'male';
        weightKg = 70.0;
        heightCm = 175.0;
        age = 25;
        activityLevel = 'moderate';
        targetWeightKg = null; // Default to no target weight
      }

      // Calculate goals using either retrieved or default values
      _goals = calculateNutritionalGoals(
        gender: gender,
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        activityLevel: activityLevel,
        targetWeightKg: targetWeightKg,
      );
      _goalStatus = LoadStatus.loaded;
      debugPrint('FoodLogProvider: Goals fetched successfully: $_goals');

    } catch (e) {
      debugPrint("FoodLogProvider: Failed to fetch user profile or calculate goals: $e");
      _goalStatus = LoadStatus.error;
      // in case of an error so the UI doesn't crash.
      _goals = calculateNutritionalGoals(
        gender: 'male', weightKg: 70.0, heightCm: 175.0, age: 25,
        activityLevel: 'moderate', targetWeightKg: null,
      );
    } finally {
      notifyListeners();
    }
  }
}

Map<String, double> calculateNutritionalGoals({
  required String gender,
  required double weightKg,       
  required double heightCm,
  required int age,
  required String activityLevel,
  required double? targetWeightKg, 
}) {
  // calculate BMR
  double bmr;
  if (gender == 'male') {
    bmr = (10 * weightKg) + (6.25 * heightCm) - (5 * age) + 5;
  } else {
    bmr = (10 * weightKg) + (6.25 * heightCm) - (5 * age) - 161;
  }

  const activityMultipliers = {
    'sedentary': 1.2, 'light': 1.375, 'moderate': 1.55, 'active': 1.725, 'very_active': 1.9,
  };
  final multiplier = activityMultipliers[activityLevel] ?? 1.55;
  final double tdee = bmr * multiplier;

  //define goal type
  String goalType = 'maintain'; // defaul
  if (targetWeightKg != null && weightKg > 0) {
    if (targetWeightKg < weightKg) {
      goalType = 'lose';
    } else if (targetWeightKg > weightKg) {
      goalType = 'gain';
    }
  }
  // ---

  double targetCalories;
  switch (goalType) {
    case 'lose': targetCalories = tdee - 500; break;
    case 'gain': targetCalories = tdee + 500; break;
    default: targetCalories = tdee; break;
  }
  if (targetCalories < 1200) targetCalories = 1200;

  // final goal
  return {
    'kcal': targetCalories,
    'protein': (targetCalories * 0.30) / 4,
    'fat': (targetCalories * 0.30) / 9,
    'carbs': (targetCalories * 0.40) / 4,
    'fiber': 28.0,
    'sugar': (targetCalories * 0.10) / 4,
  };
}