import 'package:flutter/material.dart';

class PlannedMeal {
  final String meal;
  final List<dynamic> items;
  final String rationale;
  final MaterialColor color;
  final String id; 

  PlannedMeal({
    required this.meal,
    required this.items,
    required this.rationale,
    required this.color,
  }) : id = UniqueKey().toString(); 
}


class MealPlanProvider extends ChangeNotifier {
  
  // store the meal plan list 
  final List<PlannedMeal> _plannedMeals = [];

  List<PlannedMeal> get plannedMeals => _plannedMeals;

  // add a meal
  void addMeal(PlannedMeal meal) {
    _plannedMeals.add(meal);
    notifyListeners();
  }

  // remove a meal
  void removeMeal(String mealId) {
    _plannedMeals.removeWhere((meal) => meal.id == mealId);
    notifyListeners();
  }
}