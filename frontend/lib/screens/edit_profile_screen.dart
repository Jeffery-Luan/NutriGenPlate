import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:food_science_app/widgets/ui_utils.dart';

// A editable user profile
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  // state
  bool _isLoading = true;
  final String _initialUsername = '';
  String _initialEmail = '';

  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _ageController = TextEditingController();
  final _goalWeightController = TextEditingController();

  // optional filed
  String? _selectedSex;
  String? _selectedActivityLevel;
  
  final _db = FirebaseFirestore.instance;
  User? _user;

  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    _loadProfileData();
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _ageController.dispose();
    _goalWeightController.dispose();
    super.dispose();
  }

  /// loading user's profile data 
  Future<void> _loadProfileData() async {
    if (_user == null) {
      setState(() => _isLoading = false);
      _showError("User not found. Please log in again.");
      return;
    }

    try {
      final doc = await _db.collection('users').doc(_user!.uid).get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        
        _heightController.text = data['height']?.toString() ?? '';
        _weightController.text = data['weight']?.toString() ?? '';
        _ageController.text = data['age']?.toString() ?? '';
        _goalWeightController.text = data['goal_weight']?.toString() ?? '';
        
        _initialEmail = data['email'] ?? _user!.email ?? '...';
        _selectedSex = data['sex'];
        _selectedActivityLevel = _formatActivityLevel(data['activityLevel']);

      }
    } catch (e) {
      _showError("Failed to load profile: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // helper function foe bettwe display
  String? _formatActivityLevel(String? dbValue) {
    if (dbValue == null) return null;
    if (dbValue.contains('_')) { // e.g., 'very_active'
      final parts = dbValue.split('_');
      return '${parts[0][0].toUpperCase()}${parts[0].substring(1)} ${parts[1][0].toUpperCase()}${parts[1].substring(1)}';
    }
    // e.g., 'moderate' -> 'Moderate'
    return '${dbValue[0].toUpperCase()}${dbValue.substring(1)}';
  }

  /// save the changes to firebase
  Future<void> _saveChanges() async {
    if (_user == null) return;
    
    setState(() => _isLoading = true);

    try {
      final dataToUpdate = {
        'height': double.tryParse(_heightController.text),
        'weight': double.tryParse(_weightController.text),
        'age': int.tryParse(_ageController.text),
        'goal_weight': double.tryParse(_goalWeightController.text),
        'sex': _selectedSex,
        'activityLevel': _selectedActivityLevel?.toLowerCase().replaceAll(' ', '_'),
      };
      
      // update firebase
      await _db.collection('users').doc(_user!.uid).update(dataToUpdate);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        // quit this page after save the profile
        Navigator.of(context).pop();
      }

    } catch (e) {
      _showError("Failed to save profile: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff6f7f9),
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                _buildAvatarSection(),
                const SizedBox(height: 24),
                _buildProfileForm(),
                const SizedBox(height: 24),
                _buildActionButtons(),
              ],
            ),
    );
  }

  Widget _buildAvatarSection() {
    return Column(
      children: [
        const SizedBox(height: 16),
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: const Color(0xffe9edf2),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: const Icon(Icons.person, size: 60, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Text(
          _initialUsername,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        Text(
          _initialEmail,
          style: const TextStyle(fontSize: 16, color: Colors.black54),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
        ),
      ],
    );
  }
  
  Widget _buildProfileForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Color(0x1A000000),
            offset: Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Personal Detail',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildProfileField(
            label: 'Email',
            // not editable
            controller: TextEditingController(text: _initialEmail),
            readOnly: true, 
          ),
          _buildTappableField(
            label: 'Gender',
            value: _selectedSex ?? 'Not set',
            onTap: () => showOptionSelectionSheet(
              context: context,
              title: 'Select Gender',
              options: ['Male', 'Female'],
              onSelected: (value) => setState(() => _selectedSex = value),
            ),
          ),
          _buildProfileField(
            label: 'Age',
            controller: _ageController,
            keyboardType: TextInputType.number,
          ),
          _buildProfileField(
            label: 'Height',
            controller: _heightController,
            suffix: 'cm',
            keyboardType: TextInputType.number,
          ),
          _buildProfileField(
            label: 'Weight',
            controller: _weightController,
            suffix: 'kg',
            keyboardType: TextInputType.number,
          ),
          _buildProfileField(
            label: 'Goal Weight',
            controller: _goalWeightController,
            suffix: 'kg',
            keyboardType: TextInputType.number,
          ),
          _buildTappableField(
            label: 'Activity Level',
            value: _selectedActivityLevel ?? 'Not set',
            onTap: () => showOptionSelectionSheet(
              context: context,
              title: 'Activity Level',
              options: ['Sedentary', 'Light', 'Moderate', 'Active', 'Very Active'],
              onSelected: (value) => setState(() => _selectedActivityLevel = value),
            ),
          ),
        ],
      ),
    );
  }

  /// build the save button and cancel button
  Widget _buildActionButtons() {
    return Column(
      children: [
        ElevatedButton(
          onPressed: _saveChanges,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xff1fb45b), // Green color
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Save Changes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(fontSize: 16, color: Colors.black54)),
        ),
      ],
    );
  }

  Widget _buildProfileField({
    required String label,
    required TextEditingController controller,
    String? suffix,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 16, color: Colors.black54)),
            const Spacer(),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: controller,
                readOnly: readOnly,
                keyboardType: keyboardType,
                textAlign: TextAlign.end,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  suffixText: suffix,
                  hintText: 'Not set',
                ),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: readOnly ? Colors.grey : Colors.black,
                ),
              ),
            ),
          ],
        ),
        const Divider(height: 1),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildTappableField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Row(
            children: [
              Text(label, style: const TextStyle(fontSize: 16, color: Colors.black54)),
              const Spacer(),
              Text(
                value,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
            ],
          ),
        ),
        const Divider(height: 16),
        const SizedBox(height: 16),
      ],
    );
  }
}