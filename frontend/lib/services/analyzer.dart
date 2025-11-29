// lib/services/analyzer.dart
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;

abstract class Analyzer {
  Future<Map<String, dynamic>> analyzeImage({
    required File file,
    //required double grams,
  });
}

// HTTP Implement : Connect to the Cloud Function(Firebase)
class HttpAnalyzer implements Analyzer {
  final Uri base; 
  HttpAnalyzer(this.base);

  @override
  Future<Map<String, dynamic>> analyzeImage({
    required File file,
  }) async {
    final url = base.resolve('/analyze');
    final req = http.MultipartRequest('POST', url)
      ..files.add(await http.MultipartFile.fromPath('image', file.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Backend ${res.statusCode}: ${res.body}');
  }
}
