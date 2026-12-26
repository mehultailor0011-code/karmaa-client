import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final appThemeModeProvider =
    NotifierProvider<AppThemeModeController, ThemeMode>(
      AppThemeModeController.new,
    );

class AppThemeModeController extends Notifier<ThemeMode> {
  static const _preferenceKey = 'app_theme_mode';
  int _revision = 0;

  @override
  ThemeMode build() {
    unawaited(_loadSavedMode());
    return ThemeMode.system;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _revision++;
    final previousMode = state;
    state = mode;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_preferenceKey, mode.name);
    } catch (_) {
      if (ref.mounted) state = previousMode;
      rethrow;
    }
  }

  Future<void> _loadSavedMode() async {
    final revision = _revision;
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedName = preferences.getString(_preferenceKey);
      if (!ref.mounted || savedName == null || revision != _revision) return;
      state = switch (savedName) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (error, stackTrace) {
      debugPrint('[Theme] Could not load saved theme preference: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
