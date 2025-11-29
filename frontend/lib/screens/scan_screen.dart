import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'manual_input_screen.dart';
import 'package:flutter/services.dart';
import '../services/food_api_service.dart';
import 'result_screen.dart';


class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  File? _selectedImage;
  bool _pageLoading = false;
  bool _isAnalyzing = false;
  final FoodApiService _apiService = FoodApiService();
  late TextEditingController _gramsCtrl;
  String? _recognizedName;
  int? _estimatedGrams;

  @override
  void initState() {
    super.initState();
    _gramsCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _gramsCtrl.dispose();
    super.dispose();
  }

  void _resetScan() {
    setState(() {
      _selectedImage = null;
      _recognizedName = null;
      _estimatedGrams = null;
      _gramsCtrl.clear();
      _pageLoading = false;
      _isAnalyzing = false;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (pickedFile == null) return;

      if (!mounted) return;
      setState(() {
        _selectedImage = File(pickedFile.path);
        _pageLoading = true;
        _recognizedName = null;
        _estimatedGrams = null;
        _gramsCtrl.clear();
      });
      await _recognizeFood();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick image: $e')),
      );
    }
  }

  Future<void> _recognizeFood() async {
    if (_selectedImage == null) return;

    try {
      final analysisResult = await _apiService.analyzeWithGemini(_selectedImage!);
      final dishData = analysisResult['dish'] as Map<String, dynamic>?;

      if (dishData == null || dishData['name'] == null) {
        throw Exception("AI could not identify any food. Please try another image.");
      }

      final dishName = dishData['name'] as String;
      // get estimated grams from API
      final estimatedGrams = analysisResult['estimated_grams'] as int?;

      if (!mounted) return;
      setState(() {
        _recognizedName = dishName;
        _estimatedGrams = estimatedGrams ?? 150; // set as 150 if no value from API
        _gramsCtrl.text = _estimatedGrams.toString();
        _pageLoading = false;
      });
      debugPrint("✅ Step 1 Success: Recognized '$_recognizedName' with estimated weight $_estimatedGrams g.");
    } catch (e, st) {
      debugPrint('Food recognition failed: $e\n$st');
      if (!mounted) return;
      setState(() {
        _pageLoading = false;
        _selectedImage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analysis failed: $e')),
      );
    }
  }

  /// get food nutrition data from backend
  Future<void> _onAnalyze() async {
    if (_recognizedName == null) return;
    if (_isAnalyzing) return;

    FocusScope.of(context).unfocus();
    setState(() => _isAnalyzing = true);

    try {
      // get final grams to analyse from _gramsCtrl
      final grams = int.tryParse(_gramsCtrl.text);
      if (grams == null || grams <= 0) {
        throw Exception("Please enter a valid number for grams.");
      }
      final dishName = _recognizedName!;

      final compoundsFuture = _apiService.searchPlantCompounds(dishName, grams: grams);

      debugPrint("➡️ Step 2 Start: Searching for '$dishName' with grams: $grams.");
      final plantDbResult = await _apiService.searchPlantNutrition(dishName, grams: grams);
      final plantDbItems = plantDbResult['items'] as List?;

      if (plantDbItems == null || plantDbItems.isEmpty) {
        throw Exception("Could not find nutrition data for '$dishName' in the database.");
      }
      debugPrint("✅ Step 2 Success: Found nutrition for '$dishName' in the database.");

      final finalNutrientData = plantDbItems.firstWhere(
        (item) {
          final nutrients = item['nutrients_for_grams'] as Map<String, dynamic>?;
          final kcal = nutrients?['kcal'] as num?;
          return kcal != null && kcal > 0;
        },
        orElse: () => plantDbItems.first,
      ) as Map<String, dynamic>;

      if (finalNutrientData['nutrients_for_grams'] is Map) {
        (finalNutrientData['nutrients_for_grams'] as Map<String, dynamic>)['grams'] = grams.toDouble();
      }

      final compoundsResult = await compoundsFuture;

      if (!mounted) return;

      final resultPackage = {
        ...finalNutrientData,
        'source': 'plant',
        'plant_compounds': compoundsResult,
      };

      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ResultScreen(data: resultPackage)),
      );
      //reset after complete
      setState(() {
        _selectedImage = null;
        _recognizedName = null;
        _estimatedGrams = null;
        _gramsCtrl.clear();
      });
    } catch (e, st) {
      debugPrint('Analyze flow failed: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analysis failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                }
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 40),
                      const Text(
                        'AI Food Scanner',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Take a photo of your food and get instant\nnutritional analysis powered by AI',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 40),
                      if (_selectedImage == null)
                        _buildInitialUI()
                      else
                        _buildImagePreview(),
                    ],
                  ),
                ),
              ),

              if (_selectedImage != null)
                Positioned(
                  top: 10,
                  left: 10,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black54),
                    onPressed: (_pageLoading || _isAnalyzing) ? null : _resetScan,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildInitialUI() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFeatureRow(Icons.flash_on, 'Instant food recognition'),
        const SizedBox(height: 8),
        _buildFeatureRow(Icons.check_circle_outline, 'Accurate nutrition data'),
        const SizedBox(height: 8),
        _buildFeatureRow(Icons.local_florist_outlined, 'Plant compound insights'),
        const SizedBox(height: 60),
        ElevatedButton.icon(
          onPressed: _showImageSourceDialog,
          icon: const Icon(Icons.camera_alt_outlined, size: 28),
          label: const Text('Start Scanning', style: TextStyle(fontSize: 18)),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: const Color(0xFF34C759),
            foregroundColor: Colors.white,
            elevation: 2,
          ),
        ),
        const SizedBox(height: 24),
        Text('OR', style: TextStyle(color: Colors.grey[600]), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ManualInputScreen()),
            );
          },
          icon: const Icon(Icons.keyboard, size: 28),
          label: const Text('Input Manually', style: TextStyle(fontSize: 18)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
             foregroundColor: Colors.black,
             side: BorderSide(color: Colors.grey[400]!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          "Image Preview",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.35,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12.0),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(_selectedImage!, fit: BoxFit.contain),
                if (_pageLoading)
                  Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 16),
                          Text(
                            "Recognising food...",
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        
        // ui display after analysing
        AnimatedOpacity(
          opacity: _pageLoading ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 300),
          child: Column(
            children: [
              _buildAnalysisUI(),
              const SizedBox(height: 20),
              Row(
                children: [
                  // Retake button
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_pageLoading || _isAnalyzing) ? null : _showImageSourceDialog,
                      icon: const Icon(Icons.refresh),
                      label: const Text("Retake"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.black,
                        side: BorderSide(color: Colors.grey[400]!),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Analyse button
                  Expanded(
                    child: ElevatedButton(
                      onPressed: (_recognizedName == null || _isAnalyzing) ? null : _onAnalyze,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF34C759),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isAnalyzing
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text("Analyse", style: TextStyle(fontSize: 18)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisUI() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // show food name
        Text(
          _recognizedName != null ? "Identified as: $_recognizedName" : "",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 16),
        // grams input
        TextField(
          controller: _gramsCtrl,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          enabled: _recognizedName != null,
          decoration: InputDecoration(
            labelText: 'Confirm Serving Size',
            suffixText: 'grams',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: Colors.grey[700], size: 20),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(fontSize: 16, color: Colors.grey[700])),
      ],
    );
  }
}