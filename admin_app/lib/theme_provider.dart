// TODO Implement this library.
import 'package:flutter/material.dart';

class AdminTheme extends ChangeNotifier {
  // 1. Define the static colors that your Dashboard constants need
  static const Color accent = Color(0xFF7C6FFF);
  static const Color green = Color(0xFF10B981);
  static const Color red = Color(0xFFEF4444);
  static const Color amber = Color(0xFFF59E0B);
  static const Color blue = Color(0xFF3B82F6);
  static const Color subDark = Color(0xFF94A3B8);
  static const Color textWhite = Colors.white;
  static const Color textDark = Color(0xFF1E293B);
  static const Color subLight = Color(0xFF64748B);

  // Singleton pattern to access via AdminTheme.instance
  static final AdminTheme instance = AdminTheme._internal();
  AdminTheme._internal();

  bool _darkMode = false;
  bool get darkMode => _darkMode;

  // Theme-aware Getters
  Color get bg => _darkMode ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get surface => _darkMode ? const Color(0xFF1E293B) : Colors.white;
  Color get surfaceAlt =>
      _darkMode ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
  Color get border =>
      _darkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get text => _darkMode ? Colors.white : const Color(0xFF1E293B);
  Color get sub =>
      _darkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  // Sidebar colors
  Color get sidebarBg => _darkMode ? const Color(0xFF111827) : Colors.white;
  Color get sidebarBrd =>
      _darkMode ? const Color(0xFF1F2937) : const Color(0xFFE5E7EB);
  Color get navInact => const Color(0xFF94A3B8);
  Color get userName => _darkMode ? Colors.white : const Color(0xFF1E293B);
  Color get userCard =>
      _darkMode ? const Color(0xFF1F2937) : const Color(0xFFF8FAFC);

  void toggle() {
    _darkMode = !_darkMode;
    notifyListeners();
  }
}

// 2. Define the Mixin that your Dashboard is using
mixin AdminThemeMixin<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    // Listen to theme changes to rebuild the UI
    AdminTheme.instance.addListener(_themeListener);
  }

  @override
  void dispose() {
    AdminTheme.instance.removeListener(_themeListener);
    super.dispose();
  }

  void _themeListener() {
    if (mounted) setState(() {});
  }
}
