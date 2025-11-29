import 'package:flutter/material.dart';
import 'scan_screen.dart';  // scan screen
import 'trend/trend_screen.dart'; // trend screen
import 'today/today_screen.dart';   // today screen
import 'health/health_screen.dart'; // health screen
import 'gene_screen.dart';   // gene screen

import 'package:firebase_auth/firebase_auth.dart';
import 'welcome_screen.dart'; 

import 'package:google_sign_in/google_sign_in.dart';


class PlaceholderScreen extends StatelessWidget {
  final String title;
  const PlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(child: Text(title, style: const TextStyle(fontSize: 24)));
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialIndex = 2});  //Support externally specified initial tab (default: scan)
  final int initialIndex;
  // const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  // Tracks the currently selected tab index
  late int _selectedIndex;

  static const List<Widget> _tabs = <Widget>[
    TodayScreen(), // today page
    TrendScreen(), // trend page
    ScanScreen(),  // scan page
    HealthScreen(),  // health page
    GeneScreen(),    // gene page
  ];

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex; 
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // Add the sign-out method only for testing
  Future<void> _signOut() async {
    // log out from google
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
    // Navigate back to the WelcomeScreen and remove all previous routes
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const WelcomeScreen()),
        (Route<dynamic> route) => false,
      );
    }
  }

  //icons at the button
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      body: IndexedStack(
        index: _selectedIndex,
        children: _tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.white,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today),
            label: 'today',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.trending_up),
            label: 'trend',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code_scanner),
            label: 'scan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border),
            label: 'health',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.biotech),
            label: 'gene',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF34C759),
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        onTap: _onItemTapped,
        // Fix the issue where the icon moves upwards on tap/click.
        type: BottomNavigationBarType.fixed,
      ),
        floatingActionButton: FloatingActionButton(
        onPressed: _signOut, // sign out
        tooltip: 'Logout',
        mini: true,
        child: const Icon(Icons.logout), 
      ),
    );
  }
}
