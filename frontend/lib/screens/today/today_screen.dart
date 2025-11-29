import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// Import the three new view files.
import 'food_log_view.dart';
import 'nutri_matrix_view.dart';
import 'today_meal_plan_view.dart';
import 'package:provider/provider.dart'; 
import '../../providers/food_log_provider.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final foodProvider = Provider.of<FoodLogProvider>(context, listen: false);
      
      if (foodProvider.status == LoadStatus.initial || foodProvider.status == LoadStatus.error) {
        foodProvider.fetchAndSetGoals(); 
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Automatically creates and manages the state for the TabBar and TabBarView.
    return DefaultTabController(
      length: 3, // The number of tabs.
      initialIndex: 0, // The initially selected tab index.
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // The fixed header section.
              _buildHeader(),
              const SizedBox(height: 24),
              
              // Create the TabBar with an underline indicator.
              _buildTabBar(),

              // The TabBarView now loads independent widgets imported from external files.
              const Expanded(
                child: TabBarView(
                  children: [
                    FoodLogView(),
                    NutriMatrixView(),
                    TodayMealPlanView(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Builds the header section.
  Widget _buildHeader() {
    return Column(
      children: [
        const SizedBox(height: 16),
        const Text(
          "Today's Nutrition",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormat('EEEE MMMM d').format(DateTime.now()),
          style: const TextStyle(fontSize: 16, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildTabBar() {
    return const TabBar(
      indicatorColor: Color(0xFF00C853),
      indicatorWeight: 4.0,
      labelColor: Colors.black,
      unselectedLabelColor: Colors.grey,
      labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      tabs: [
        Tab(text: 'Food Log'),
        Tab(text: 'NutriMatrix'),
        Tab(text: 'Meal Plan'),
      ],
    );
  }
}

