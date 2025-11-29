import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/app_health_service.dart';
import '../../services/health_backend_service.dart';
import 'health_overview_page.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  // UI state
  bool _isConnected = false;
  bool _showOverview = false;

  // Services
  final _svc = AppHealthService();
  final _backend = HealthBackendService();

  // UI data
  List<HealthMetric> _metrics = [];
  String _gender = '—', _ageText = '—', _heightText = '—', _weightText = '—';
  String _scoreText = '—';
  double _scoreRatio = 0.0;

  // Original value (for calculating BMI)
  double? _heightCm;
  double? _weightKg;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: _buildCustomAppBar(),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: _buildContent(),
      ),
    );
  }

  AppBar _buildCustomAppBar() {
    final isOverviewVisible = _isConnected && _showOverview;
    final isBackButtonVisible = _isConnected;

    return AppBar(
      elevation: 0,
      backgroundColor: Colors.grey[100],
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new,
          color: isBackButtonVisible ? Colors.grey[600] : Colors.transparent,
        ),
        onPressed: isBackButtonVisible
            ? () {
                setState(() {
                  _isConnected = false;
                  _showOverview = false;
                  _metrics = [];
                });
              }
            : null,
      ),
      title: isOverviewVisible
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Health Overview',
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  DateFormat('EEEE, MMMM d').format(DateTime.now()),
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            )
          : null,
      centerTitle: true,
      actions: [
        IconButton(
          icon: Icon(
            isOverviewVisible ? Icons.tune : Icons.more_horiz,
            color: Colors.grey[600],
          ),
          onPressed: () {},
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_isConnected) {
      if (_showOverview) {
        return HealthOverviewContent(
          metrics: _metrics,
          gender: _gender,
          ageText: _ageText,
          heightText: _heightText,
          weightText: _weightText,
          scoreText: _scoreText,
          scoreRatio: _scoreRatio,
        );
      } else {
        return _buildConnectedConfirmationState();
      }
    } else {
      return _buildNotConnectedState();
    }
  }

  // --- State 1: Not connected ---

  Widget _buildNotConnectedState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),
        const Text(
          'Connect your Health Data',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Get personalized nutrition from your\nheart rate, sleep, activity and weight.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: Colors.black54, height: 1.5),
        ),
        const SizedBox(height: 40),
        _buildFeature('Only reads data you turn on'),
        const SizedBox(height: 16),
        _buildFeature('Revoke anytime in Health app'),
        const SizedBox(height: 16),
        _buildFeature('No selling of personal data'),
        const Spacer(),
        Center(
          child: ElevatedButton(
            onPressed: _handleConnectPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF34C759),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Connect to Apple Health',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const Spacer(),
      ],
    );
  }

  Future<void> _handleConnectPressed() async {
    // 1) HealthKit authorization
    final ok = await _svc.requestAuthorization();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Health permission denied')));
      return;
    }

    // 2) Apple Health + Firebase Profile
    final snapF = _svc.readSnapshot();
    final profileF = _loadProfileFromFirestore();

    final snap = await snapF; // Apple Health（local）
    final profile = await profileF; // Subscriber data of Firebase

    if (!mounted) return;

    // --- Firebase data (gender/age/height/weight) ---
    setState(() {
      _gender = profile.gender ?? '—';
      _heightCm   = profile.heightCm;
      _weightKg   = profile.weightKg;
      _heightText = _heightCm == null ? '—' : '${_heightCm!.toStringAsFixed(0)} cm';
      _weightText = _weightKg == null ? '—' : _trimZeros(_weightKg!, suffix: ' kg');
      _ageText    = profile.age == null ? '—' : profile.age.toString();
    });

    // --- Apple Health Local Baseline Indicators ---
    int steps = snap.stepsToday;
    double? hr = snap.lastHeartRate;

    // 3) Backend aggregation: Coverage of similar indicators
    try {
      final now = DateTime.now().toUtc();
      final list = await _backend.getHealthList(
        from: now.subtract(const Duration(hours: 24)),
        to: now,
        kinds: const ['steps', 'weightKg', 'heartRateBpm'],
      );

      num? _lastValue(String kind) {
        final items = list.where((e) => e.kind == kind).toList();
        if (items.isEmpty) return null;
        final v = items.first.value ?? items.first.count;
        return v;
      }

      final beSteps = _lastValue('steps');
      final beWeight = _lastValue('weightKg');
      final beHr = _lastValue('heartRateBpm');

      if (beSteps != null) steps = beSteps.toInt();
      if (beHr != null) hr = beHr.toDouble();
      if (beWeight != null) {
        _weightKg = beWeight.toDouble();
        _weightText = _trimZeros(_weightKg!, suffix: ' kg');
      }
    } catch (_) {}

    // BMI
    String bmiText = '—';
    if (_heightCm != null && _weightKg != null && _heightCm! > 0) {
      final hM = _heightCm! / 100.0;
      final bmi = _weightKg! / (hM * hM);
      bmiText = bmi.toStringAsFixed(1);
    }

    final hrText = hr == null ? '—' : hr.toStringAsFixed(0);

    // 4) Assemble the indicator card
    _metrics = [
      HealthMetric(
        icon: Icons.favorite_border,
        iconColor: Colors.green,
        title: 'Heart Rate',
        value: hrText,
        unit: 'bpm',
        status: 'latest',
      ),
      HealthMetric(
        icon: Icons.directions_walk,
        iconColor: Colors.green,
        title: 'Steps',
        value: _fmtInt(steps),
        unit: '',
        status: 'last 24h',
        trend: Trend.up,
      ),
      HealthMetric(
        icon: Icons.bloodtype_outlined,
        iconColor: Colors.green,
        title: 'Blood Pressure',
        value: '—',
        unit: '',
        status: '—',
      ),
      HealthMetric(
        icon: Icons.air,
        iconColor: Colors.green,
        title: 'SpO₂',
        value: '—',
        unit: '%',
        status: '—',
      ),
      HealthMetric(
        icon: Icons.scale_outlined,
        iconColor: Colors.green,
        title: 'BMI',
        value: bmiText,
        unit: '',
        status: '—',
      ),
      HealthMetric(
        icon: Icons.monitor_weight_outlined,
        iconColor: Colors.green,
        title: 'Weight',
        value: _weightText,
        unit: '',
        status: 'from profile/BE',
      ),
      HealthMetric(
        icon: Icons.height,
        iconColor: Colors.green,
        title: 'Height',
        value: _heightText,
        unit: '',
        status: 'from profile',
      ),
      HealthMetric(
        icon: Icons.bedtime_outlined,
        iconColor: Colors.green,
        title: 'Sleep',
        value: '—',
        unit: 'h',
        status: '—',
      ),
    ];

    // User's health Score / 100
    // TODO: When get all health data, it automatically calculate the score
    _scoreText = '91/100';
    _scoreRatio = 0.91;

    setState(() {
      _isConnected = true; // Entry health connectation page
      _showOverview = false;
    });
  }

  // --- Read User's data from firebase（gender / age / heightCm / weightKg）---
  Future<_Profile> _loadProfileFromFirestore() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return const _Profile();

      final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (!doc.exists) return const _Profile();

      final data = doc.data()!;
      print('🔍 Firestore raw profile data: $data');

      // Compatible with different field names
      String? gender =
          (data['gender'] ?? data['profile.gender'] ?? data['sex'])?.toString();
      num? heightNum =
          data['heightCm'] ?? data['height'] ?? data['profile.heightCm'];
      num? weightNum =
          data['weightKg'] ?? data['weight'] ?? data['profile.weightKg'];
      num? ageNum = data['age'] ?? data['profile.age'];

     // print (Testing)
      print(
          '✅ Parsed Profile from Firestore -> gender:$gender, height:$heightNum, weight:$weightNum, age:$ageNum');

      return _Profile(
        gender: gender?.trim(),
        heightCm: heightNum?.toDouble(),
        weightKg: weightNum?.toDouble(),
        age: ageNum?.toInt(),
      );
    } catch (e) {
      print('⚠️ Failed to load Firestore profile: $e');
      return const _Profile();
    }
  }

  

  // --- State 2: Connected confirmation ---
  Widget _buildConnectedConfirmationState() {
    final stepsCard = _metrics.firstWhere(
      (m) => m.title == 'Steps',
      orElse: () => HealthMetric(
        icon: Icons.directions_walk,
        iconColor: Colors.green,
        title: 'Steps',
        value: '0',
        unit: '',
        status: 'last 24h',
      ),
    );

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.check_circle_outline,
            color: Color(0xFF34C759),
            size: 64,
          ),
          const SizedBox(height: 24),
          const Text(
            'Connected to Apple Health',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Steps (24h): ${stepsCard.value}',
            style: const TextStyle(fontSize: 16, color: Colors.black54),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => setState(() => _showOverview = true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF34C759),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Manage data types',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Change permissions anytime in the Health app.',
            style: TextStyle(fontSize: 14, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  // --- helpers ---

  Widget _buildFeature(String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF34C759),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 12),
        Text(text, style: const TextStyle(fontSize: 16, color: Colors.black87)),
      ],
    );
  }

  String _fmtInt(int v) {
    final s = v.toString();
    return s.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }

  String _trimZeros(num v, {String suffix = ''}) {
    final s = v.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '');
    return suffix.isEmpty ? s : '$s$suffix';
  }
}

// profile model
class _Profile {
  final String? gender;
  final double? heightCm;
  final double? weightKg;
  final int? age;

  const _Profile({this.gender, this.heightCm, this.weightKg, this.age});
}
