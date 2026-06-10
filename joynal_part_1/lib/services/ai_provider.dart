import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AIProvider extends ChangeNotifier {
  static const String _aiEnabledKey = 'ai_enabled';
  bool _aiEnabled = true;

  AIProvider() {
    _loadAIEnabled();
  }

  bool get aiEnabled => _aiEnabled;

  Future<void> _loadAIEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    _aiEnabled = prefs.getBool(_aiEnabledKey) ?? true;
    notifyListeners();
  }

  Future<void> setAIEnabled(bool enabled) async {
    _aiEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_aiEnabledKey, enabled);
    notifyListeners();
  }

  Future<void> toggleAIEnabled() async {
    await setAIEnabled(!aiEnabled);
  }
}
