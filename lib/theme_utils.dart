import 'dart:ui';
import 'package:flutter/material.dart';

class AppTheme {
  // Colors
  static const Color darkBackgroundStart = Color(0xFF141E30);
  static const Color darkBackgroundEnd = Color(0xFF243B55);

  static const Color lightBackgroundStart = Color(0xFFF5F7FA); // Soft off-white
  static const Color lightBackgroundEnd = Color(0xFFC3CFE2); // Misty Blue/Grey
  
  static const Color accentColor = Color(0xFF00C6FF); // Neon Blue
  static const Color secondaryAccent = Color(0xFF0072FF); // Deep Blue
  static const Color darkText = Color(0xFF1A1F36); // Deep Blue Grey for Light Mode Text
  
  static const LinearGradient darkMainGradient = LinearGradient(
    colors: [darkBackgroundStart, darkBackgroundEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient lightMainGradient = LinearGradient(
    colors: [lightBackgroundStart, lightBackgroundEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassGradientDark = LinearGradient(
    colors: [
      Color(0x2AFFFFFF), // White with 0.16 opacity
      Color(0x0DFFFFFF), // White with 0.05 opacity
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassGradientLight = LinearGradient(
    colors: [
      Color(0x99FFFFFF), 
      Color(0x66FFFFFF), 
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const LinearGradient buttonGradient = LinearGradient(
    colors: [Color(0xFF00C6FF), Color(0xFF0072FF)],
  );
}

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final double blur;
  final Gradient? borderGradient;
  final VoidCallback? onTap;

  const GlassContainer({
    super.key,
    required this.child,
    this.width = double.infinity,
    this.height,
    this.padding = const EdgeInsets.all(20),
    this.margin = EdgeInsets.zero,
    this.borderRadius = 20,
    this.blur = 15,
    this.borderGradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget container = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.65),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.1) : Colors.white.withOpacity(0.8),
              width: 1.5,
            ),
            gradient: isDark ? AppTheme.glassGradientDark : AppTheme.glassGradientLight,
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black.withOpacity(0.1) : Colors.black.withOpacity(0.05),
                blurRadius: 20,
                spreadRadius: -5,
              ),
            ],
          ),
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: Padding(padding: margin, child: container),
      );
    }

    return Padding(padding: margin, child: container);
  }
}

class BackgroundScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  const BackgroundScaffold({
    super.key, 
    required this.body, 
    this.appBar, 
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark ? AppTheme.darkMainGradient : AppTheme.lightMainGradient,
        ),
        child: SafeArea(child: body),
      ),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

