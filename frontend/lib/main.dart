import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

import 'package:provider/provider.dart';
import 'providers/food_log_provider.dart';
import 'providers/meal_plan_provider.dart';

import 'screens/welcome_screen.dart';
import 'screens/main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase (without any automatic login)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('✅ Firebase apps: ${Firebase.apps.map((a) => a.name).toList()}');

  // Check the current status of the Firebase user (for debugging purposes!!)
  // final user = FirebaseAuth.instance.currentUser;

  // if (user == null) {
  //   debugPrint('⚠️ There is currently no logged-in user.');
  // } else {
  //   final token = await user.getIdToken();
  //   if (token != null && token.isNotEmpty) {
  //     debugPrint('✅ Logged-in user：${user.uid}');
  //     debugPrint('🔑 Token fragment：${token.substring(0, 20)}...');
  //   } else {
  //     debugPrint('⚠️ Unable to obtain Token. ');
  //   }
  // }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => FoodLogProvider()),
        ChangeNotifierProvider(create: (_) => MealPlanProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // During initialization, display a loading screen first to avoid a blank screen
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          // If there is a user → Go to the main interface
          // If there is no user → Go to the welcome/login interface
          return snapshot.hasData ? const MainScreen() : const WelcomeScreen();
        },
      ),
    );
  }
}
