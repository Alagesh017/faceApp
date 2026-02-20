import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home.dart';
import 'theme_utils.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isDark = false; // Default preference state

  @override
  void initState() {
    super.initState();
    // Initialize state based on current theme
    _isDark = Get.isDarkMode;
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final bool seen = prefs.getBool('seenOnboarding') ?? false;
    if (seen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.off(() => const AppShell());
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentPage = index;
    });
  }

  void _nextPage() {
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seenOnboarding', true);

    // Navigate to Home
    Get.off(() => const AppShell(), 
      transition: Transition.fadeIn, 
      duration: const Duration(milliseconds: 800)
    );
  }

  void _toggleTheme(bool isDark) {
    setState(() {
      _isDark = isDark;
    });
    Get.changeThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }

  @override
  Widget build(BuildContext context) {
    // Determine text color based on current theme (which changes dynamically)
    final isThemeDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isThemeDark ? Colors.white : Colors.black87;
    final subTextColor = isThemeDark ? Colors.white70 : Colors.black54;

    return BackgroundScaffold(
      body: Column(
        children: [
          // Skip Button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextButton(
                  onPressed: _finishOnboarding,
                  child: Text(
                    "Skip",
                    style: TextStyle(
                      color: isThemeDark ? Colors.white60 : Colors.black54,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            // Page View
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                children: [
                  // Page 1: Welcome
                  _buildPage(
                    icon: Icons.face_retouching_natural,
                    title: "Welcome to FaceRec",
                    description: "Experience the future of attendance with secure and fast face recognition technology.",
                    textColor: textColor,
                    subTextColor: subTextColor,
                  ),

                  // Page 2: Features
                  _buildPage(
                    icon: Icons.security,
                    title: "Secure & Fast",
                    description: "Enroll staff members with our advanced 10-step guidance system for maximum accuracy.",
                    textColor: textColor,
                    subTextColor: subTextColor,
                  ),

                  // Page 3: Theme Preference
                  _buildThemePage(textColor, subTextColor),
                ],
              ),
            ),

            // Indicators & Button
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Page Indicators
                  Row(
                    children: List.generate(3, (index) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 8),
                        height: 8,
                        width: _currentPage == index ? 24 : 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index 
                            ? AppTheme.accentColor 
                            : (isThemeDark ? Colors.white24 : Colors.black12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),

                  // Next / Get Started Button
                  GestureDetector(
                    onTap: _nextPage,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: AppTheme.buttonGradient,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accentColor.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Text(
                            _currentPage == 2 ? "Get Started" : "Next",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          if (_currentPage != 2) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildPage({
    required IconData icon, 
    required String title, 
    required String description,
    required Color textColor,
    required Color subTextColor,
  }) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.accentColor.withOpacity(0.1),
              border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentColor.withOpacity(0.2),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Icon(icon, size: 80, color: AppTheme.accentColor),
          ),
          const SizedBox(height: 40),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: subTextColor,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemePage(Color textColor, Color subTextColor) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "Choose Your Style",
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "Select the appearance that suits you best.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: subTextColor,
            ),
          ),
          const SizedBox(height: 50),
          
          // Theme Options
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildThemeOption(
                title: "Light",
                icon: Icons.light_mode,
                isSelected: !_isDark,
                onTap: () => _toggleTheme(false),
                textColor: textColor,
              ),
              const SizedBox(width: 24),
              _buildThemeOption(
                title: "Dark",
                icon: Icons.dark_mode,
                isSelected: _isDark,
                onTap: () => _toggleTheme(true),
                textColor: textColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required Color textColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.accentColor : textColor.withOpacity(0.2),
            width: 2,
          ),
          boxShadow: isSelected ? [
            BoxShadow(
              color: AppTheme.accentColor.withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 5),
            )
          ] : [],
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 40,
              color: isSelected ? Colors.white : textColor.withOpacity(0.7),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
