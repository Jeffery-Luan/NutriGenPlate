import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

// Imports for image compression
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

import '../providers/food_log_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A service class to handle all API communications with the backend
class FoodApiService {
  // The base URL for all backend API endpoints
  static const String _baseUrl =
      'https://us-central1-food-science-app-9c60f.cloudfunctions.net';

  // ==========================
  // Auth-aware HTTP sender
  // ==========================
  Future<http.Response> _sendWithAuth(
    Future<http.Response> Function(String token) sender,
  ) async {
    var user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('No Firebase user. Please sign in first.');
    }
    // First try with a fresh token
    String? token = await user!.getIdToken(true);
    if (token == null || token.isEmpty) {
      // Refresh again
      await user.reload();
      token = await user.getIdToken(true);
    }
    if (token == null || token.isEmpty) {
      throw Exception('Unable to obtain Firebase ID token');
    }
    // Try again
    http.Response res = await sender(token);
    // If appreant 401/403, try to refresh
    if (res.statusCode == 401 || res.statusCode == 403) {
      String? refreshed = await user.getIdToken(true);
      if (refreshed == null || refreshed.isEmpty) {
        await user.reload();
        refreshed = await user.getIdToken(true);
      }
      if (refreshed == null || refreshed.isEmpty) {
        return res;
      }
      res = await sender(refreshed);
    }
    return res;
  }

  // If you later have public endpoints, you can still use this helper
  Future<Map<String, String>> _getAuthHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint("Warning: User is not logged in, cannot get idToken.");
      return {'Content-Type': 'application/json', 'Accept': 'application/json'};
    }
    try {
      final idToken = await user.getIdToken(true);
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $idToken',
      };
    } catch (e) {
      debugPrint("Error: Failed to get idToken: $e");
      return {'Content-Type': 'application/json', 'Accept': 'application/json'};
    }
  }

  // ==========================
  // Image helpers
  // ==========================
  /// Compresses an image file until its size is under 1MB
  Future<File> _compressUntilUnder1MB(File file) async {
    final dir = await getTemporaryDirectory();
    var targetPath = "${dir.absolute.path}/temp.jpg";
    var result = file;
    int quality = 85;

    while (await result.length() > 1048576 && quality > 40) {
      final compressedFile = await FlutterImageCompress.compressAndGetFile(
        result.absolute.path,
        targetPath,
        quality: quality,
        minWidth: 1024,
        minHeight: 1024,
      );
      if (compressedFile != null) {
        result = File(compressedFile.path);
      }
      quality -= 10;
    }
    debugPrint(
      'Compressed image size: ${(await result.length() / 1024).toStringAsFixed(1)} KB',
    );
    return result;
  }

  /// Converts an image file into a Base64 encoded string for JSON transport
  Future<String> _imageToBase64(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    debugPrint(
      'Image size before sending: ${(bytes.length / 1024).toStringAsFixed(1)} KB',
    );
    return base64Encode(bytes);
  }

  // ==========================
  // API calls
  // ==========================

  /// Recognizes food in an image by sending it to the /analyzeDb endpoint
  Future<Map<String, dynamic>> analyzeWithGemini(File imageFile) async {
    final compressedImage = await _compressUntilUnder1MB(imageFile);
    final imageBase64 = await _imageToBase64(compressedImage);
    final payload = {'imageBase64': imageBase64};
    final uri = Uri.parse('$_baseUrl/analyzeDb');

    debugPrint('➡️ POST $uri');
    final res = await _sendWithAuth((token) {
      return http.post(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(payload),
      );
    });

    if (res.statusCode == 200) {
      debugPrint('✅ 200 OK Response from /analyzeDb: ${res.body}');
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      // The actual result from the third-party service is nested under the 'result' key
      return body;
    }
    else if (res.statusCode == 422) {
      debugPrint(' 422 Response from /analyzeDb (Identification failed): ${res.body}');
      throw Exception("Couldn't identify food, please try again.");
    }
    else {
      debugPrint('analyzeWithDb failed: ${res.statusCode} ${res.body}');
      throw Exception('Failed to get name from Gemini. Server responded with ${res.statusCode}.');
    }
  }

  /// Searches for nutrition data based on a food query and optional weight
  Future<Map<String, dynamic>> searchPlantNutrition(
    String query, {
    int? grams,
  }) async {
    final params = {'q': query, if (grams != null) 'grams': grams.toString()};
    final uri = Uri.parse(
      '$_baseUrl/plantNutritionSearch',
    ).replace(queryParameters: params);

    debugPrint('➡️ GET $uri');
    final res = await _sendWithAuth((token) {
      return http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode == 200) {
      debugPrint('✅ 200 /plantNutritionSearch');
      return jsonDecode(res.body) as Map<String, dynamic>;
    } else {
      debugPrint('plantNutritionSearch failed: ${res.statusCode} ${res.body}');
      throw Exception(
        'Failed to search plant nutrition. Server responded with ${res.statusCode}.',
      );
    }
  }

  /// Searches for phytochemicals based on a food name
  Future<Map<String, dynamic>> searchPlantCompounds(
    String foodName, {
    int? grams,
  }) async {
    final params = {
      'food': foodName,
      if (grams != null) 'grams': grams.toString(),
    };
    final uri = Uri.parse(
      '$_baseUrl/plantCompoundsSearch',
    ).replace(queryParameters: params);

    debugPrint('➡️ GET $uri');
    final res = await _sendWithAuth((token) {
      return http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode == 200) {
      debugPrint('✅ 200 /plantCompoundsSearch');
      return jsonDecode(res.body) as Map<String, dynamic>;
    } else {
      debugPrint('plantCompoundsSearch failed: ${res.statusCode} ${res.body}');
      // Return an empty object to prevent the main process from crashing
      return {};
    }
  }

  /// Fetches all food logs for the current day from the /foodlogToday endpoint
  Future<List<FoodLog>> getFoodLogsForToday() async {
    final tzOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
    final params = {'tzOffsetMinutes': tzOffsetMinutes.toString()};
    final uri = Uri.parse(
      '$_baseUrl/foodlogToday',
    ).replace(queryParameters: params);

    debugPrint('➡️ GET $uri');
    final res = await _sendWithAuth((token) {
      return http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode == 200) {
      debugPrint('✅ 200 /foodlogToday');
      final Map<String, dynamic> data = jsonDecode(res.body);
      final List<dynamic> items = data['items'] ?? [];
      return items
          .map((json) => FoodLog.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      debugPrint('getFoodLogsForToday failed: ${res.statusCode} ${res.body}');
      throw Exception(
        'Failed to load today\'s food logs. Server responded with ${res.statusCode}.',
      );
    }
  }

  /// Creates a new food log entry in the database
  Future<FoodLog> createFoodLog({
    required Map<String, dynamic> dish,
    required int grams,
    required Map<String, dynamic> nutrients,
    required String source,
    List<dynamic>? compounds,
  }) async {
    final payload = {
      'dish': dish,
      'grams': grams,
      'nutrients': nutrients,
      'source': source,
      if (compounds != null) 'compounds': compounds,
    };
    final uri = Uri.parse('$_baseUrl/foodlogCreate');

    debugPrint('➡️ POST $uri');
    final res = await _sendWithAuth((token) {
      return http.post(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(payload),
      );
    });

    if (res.statusCode == 200 || res.statusCode == 201) {
      debugPrint('✅ ${res.statusCode} /foodlogCreate');
      final Map<String, dynamic> createdLogJson = jsonDecode(res.body);
      return FoodLog.fromJson(createdLogJson);
    } else {
      debugPrint('createFoodLog failed: ${res.statusCode} ${res.body}');
      throw Exception(
        'Failed to create food log. Server responded with ${res.statusCode}.',
      );
    }
  }

  /// Deletes a food log entry from the database using its ID
  Future<void> deleteFoodLog(String logId) async {
    final params = {'id': logId};
    final uri = Uri.parse(
      '$_baseUrl/foodlogDelete',
    ).replace(queryParameters: params);

    debugPrint('➡️ DELETE $uri');
    final res = await _sendWithAuth((token) {
      return http.delete(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode == 200 || res.statusCode == 204) {
      debugPrint('✅ Log deleted successfully on the server.');
    } else {
      debugPrint('deleteFoodLog failed: ${res.statusCode} ${res.body}');
      throw Exception(
        'Failed to delete food log. Server responded with ${res.statusCode}.',
      );
    }
  }

  /// Fetch food logs for a custom time window (used by Trend page)
  Future<List<FoodLog>> getFoodLogsByRange({
    required DateTime fromLocal, // Local time zone begins (inclusive)
    required DateTime toLocal, // End of local time zone (inclusive)
    int limit = 200,
  }) async {
    final tzOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;

    int toUtcMs00(DateTime localDate) {
      final local00 = DateTime(
        localDate.year,
        localDate.month,
        localDate.day,
      ).millisecondsSinceEpoch;
      return local00 - tzOffsetMinutes * 60 * 1000;
    }

    final fromMs = toUtcMs00(fromLocal);
    final toMs =
        toUtcMs00(toLocal) + 24 * 3600 * 1000 - 1; // local 23:59:59.999

    final uri = Uri.parse('$_baseUrl/foodlogList').replace(
      queryParameters: {'from': '$fromMs', 'to': '$toMs', 'limit': '$limit'},
    );

    debugPrint('➡️ GET $uri');
    final res = await _sendWithAuth((token) {
      return http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode != 200) {
      throw Exception('foodlogList failed: ${res.statusCode} ${res.body}');
    }
    final Map<String, dynamic> data = jsonDecode(res.body);
    final List<dynamic> items = data['items'] ?? [];
    return items
        .map((j) => FoodLog.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  /// Fetches AI-powered diet recommendations based on a user's recent history
  Future<Map<String, dynamic>> getRecommendations({int days = 7}) async {
    final params = {'days': days.toString()};
    final uri = Uri.parse(
      '$_baseUrl/recommend',
    ).replace(queryParameters: params);

    debugPrint('➡️ GET $uri');
    final res = await _sendWithAuth((token) {
      return http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    });

    if (res.statusCode == 200) {
      debugPrint('✅ 200 /recommend');
      return jsonDecode(res.body) as Map<String, dynamic>;
    } else {
      debugPrint('getRecommendations failed: ${res.statusCode} ${res.body}');
      throw Exception(
        'Failed to get AI recommendations. Server responded with ${res.statusCode}.',
      );
    }
  }
}
