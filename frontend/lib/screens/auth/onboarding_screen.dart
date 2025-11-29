import 'package:flutter/material.dart';

import 'signup_screen.dart';
import 'package:food_science_app/widgets/onboarding_widgets.dart';
import 'package:food_science_app/widgets/ui_utils.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../paywall_screen.dart';   

class OnboardingScreen extends StatefulWidget {
  final bool isFromSocialSignIn;

  const OnboardingScreen({
    super.key,
    this.isFromSocialSignIn = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  final Map<String, dynamic> _userData = {};

  String? _selectedSex;
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _goalWeightController = TextEditingController();

  String? _selectedActivityLevel;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(() {
      final p = _pageController.page?.round();
      if (p != null && p != _currentPage) {
        setState(() => _currentPage = p);
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _goalWeightController.dispose();
    super.dispose();
  }

  // ---------- Navigate to the email registration page ----------
  void _navigateToSignUp() {
    _collectFormInto(_userData);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SignUpScreen(profileData: _userData)),
    );
  }

  // ---------- Social Login: Save information and proceed to subscription ----------
  Future<void> _saveProfileAndFinish() async {
    _collectFormInto(_userData);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User is not logged in.');

      final userId = user.uid;

      // Complete the basic information
      _userData['email'] = user.email;
      if (user.displayName != null) {
        _userData['displayName'] = user.displayName;
      }
      _userData['createdAt'] = FieldValue.serverTimestamp();

      // Write to/merge into Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .set(_userData, SetOptions(merge: true));

      if (!mounted) return;

      // Data saved successfully → Enter the subscription page
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to save profile: ${e.toString()}'),
        ),
      );
    }
  }

  // ---------- Collect input ----------
  void _collectFormInto(Map<String, dynamic> dest) {
    dest['age'] = int.tryParse(_ageController.text);
    dest['height'] = double.tryParse(_heightController.text);
    dest['weight'] = double.tryParse(_weightController.text);
    dest['goal_weight'] = double.tryParse(_goalWeightController.text);
    dest['sex'] = _selectedSex?.toLowerCase();
    dest['activityLevel'] =
        _selectedActivityLevel?.toLowerCase().replaceAll(' ', '_');
  }

  void _goBack() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  // ---------- Page 1: Basic Information ----------
  Widget _buildProfilePage() {
    return OnboardingStep(
      icon: Icons.person_outline,
      title: 'About You',
      description:
          'Before we start, please answer some questions. This helps us provide a better eating plan for you.',
      content: Column(
        children: [
          TappableField(
            hint: 'Gender',
            value: _selectedSex ?? '',
            icon: Icons.people_outline,
            onTap: () => showOptionSelectionSheet(
              context: context,
              title: 'Select Gender',
              options: const ['Male', 'Female'],
              onSelected: (v) => setState(() => _selectedSex = v),
            ),
          ),
          const SizedBox(height: 16),
          TappableField(
            hint: 'Age',
            value: _ageController.text,
            icon: Icons.cake_outlined,
            onTap: () => showInputBottomSheet(
              context: context,
              title: 'Age',
              controller: _ageController,
              suffix: 'years',
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 16),
          TappableField(
            hint: 'Height',
            value:
                _heightController.text.isEmpty ? '' : '${_heightController.text} cm',
            icon: Icons.height,
            onTap: () => showInputBottomSheet(
              context: context,
              title: 'Height',
              controller: _heightController,
              suffix: 'cm',
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 16),
          TappableField(
            hint: 'Weight',
            value:
                _weightController.text.isEmpty ? '' : '${_weightController.text} kg',
            icon: Icons.monitor_weight_outlined,
            onTap: () => showInputBottomSheet(
              context: context,
              title: 'Weight',
              controller: _weightController,
              suffix: 'kg',
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 16),
          TappableField(
            hint: 'Activity Level',
            value: _selectedActivityLevel ?? '',
            icon: Icons.directions_run,
            onTap: () => showOptionSelectionSheet(
              context: context,
              title: 'Activity Level',
              options: const [
                'Sedentary',
                'Light',
                'Moderate',
                'Active',
                'Very Active'
              ],
              onSelected: (v) => setState(() => _selectedActivityLevel = v),
            ),
          ),
        ],
      ),
      onNext: () => _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      ),
      isFirstPage: true,
    );
  }

  // ---------- Page 2: Target ----------
  Widget _buildGoalPage() {
    return OnboardingStep(
      icon: Icons.track_changes,
      title: 'Your Goal',
      description: 'Customize your goal',
      content: Column(
        children: [
          TappableField(
            hint: 'Goal Weight',
            value: _goalWeightController.text.isEmpty
                ? ''
                : '${_goalWeightController.text} kg',
            icon: Icons.flag_outlined,
            onTap: () => showInputBottomSheet(
              context: context,
              title: 'Goal Weight',
              controller: _goalWeightController,
              suffix: 'kg',
              keyboardType: TextInputType.number,
            ),
          ),
        ],
      ),
      onNext: () {
        if (widget.isFromSocialSignIn) {
          _saveProfileAndFinish();   // Social Login: Save and then subscribe
        } else {
          _navigateToSignUp();       // Email registration: Go to the registration page
        }
      },
      isLastPage: true,
      onBack: _goBack,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _buildProfilePage(),
      _buildGoalPage(),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: pages,
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.black, size: 30),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
