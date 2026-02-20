import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'splash_screen.dart';
import 'theme_utils.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Face Recognition',
      themeMode: ThemeMode.system, // Allow switching
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: AppTheme.accentColor,
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Roboto',
        colorScheme: const ColorScheme.light(
          primary: AppTheme.accentColor,
          secondary: AppTheme.secondaryAccent,
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: AppTheme.accentColor,
        scaffoldBackgroundColor: const Color(0xFF141E30),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 22, 
            fontWeight: FontWeight.bold, 
            letterSpacing: 1.2
          ),
        ),
        colorScheme: const ColorScheme.dark(
          primary: AppTheme.accentColor,
          secondary: AppTheme.secondaryAccent,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

