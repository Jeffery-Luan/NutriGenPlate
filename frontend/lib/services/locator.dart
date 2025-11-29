// lib/services/locator.dart
import 'package:food_science_app/services/analyzer.dart';
import 'package:food_science_app/services/trends.dart';
import 'package:food_science_app/services/food_api_service.dart';

const bool kUseMockAnalyzer = false;
const bool kUseMockTrends = false;

// -------- Trend repo -----------
TrendsRepo? _trendsRepo;
TrendsRepo makeTrendsRepo() => _trendsRepo ??= TrendsRepoHttp(FoodApiService());

// -------- Analyzer -------------
Analyzer? _analyzer;

Analyzer makeAnalyzer() =>
    _analyzer ??= HttpAnalyzer(
      Uri.parse(
        'https://us-central1-food-science-app-9c60f.cloudfunctions.net/recognizeFood',
      ),
    );

