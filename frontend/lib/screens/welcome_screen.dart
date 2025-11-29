import 'package:flutter/material.dart';

import 'auth/login_screen.dart';
import 'auth/onboarding_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // set background colour
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          // column layout
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            
            child: Column(
              // align center
              mainAxisAlignment: MainAxisAlignment.center,
              // adjust the button size
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // title text
                const Text(
                  'Welcome To\nNutriGenPlate!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00C853),
                  ),
                ),
                // space between text and buttons
                const SizedBox(height: 100),
                // "Sign in" button
                ElevatedButton(
                  onPressed: () {
                    // button nevagation to login screen
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    // button color
                    backgroundColor: Colors.grey[300],
                    // button size
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    // button shape
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Sign in',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // "Create a new account?" text button
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const OnboardingScreen()),
                    );
                  },
                  child: const Text(
                    'Create a new account?',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.black54,
                      decoration: TextDecoration.underline,
                    ),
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