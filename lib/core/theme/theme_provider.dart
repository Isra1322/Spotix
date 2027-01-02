import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class BluePalette {
  const BluePalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
  });

  final String id;
  final String name;
  final Color primary;
  final Color secondary;
}

const List<BluePalette> kBluePalettes = [
  BluePalette(
    id: 'electrico',
    name: 'Eléctrico',
    primary: Color(0xFF1D8CF8),
    secondary: Color(0xFF38BDF8),
  ),
  BluePalette(
    id: 'zafiro',
    name: 'Zafiro',
    primary: Color(0xFF2563EB),
    secondary: Color(0xFF60A5FA),
  ),
  BluePalette(
    id: 'cian',
    name: 'Cian',
    primary: Color(0xFF0891B2),
    secondary: Color(0xFF22D3EE),
  ),
  BluePalette(
    id: 'indigo',
    name: 'Índigo',
    primary: Color(0xFF4F46E5),
    secondary: Color(0xFF818CF8),
  ),
  BluePalette(
    id: 'cielo',
    name: 'Cielo',
    primary: Color(0xFF0284C7),
    secondary: Color(0xFF7DD3FC),
  ),
  BluePalette(
    id: 'turquesa',
    name: 'Turquesa',
    primary: Color(0xFF0D9488),
    secondary: Color(0xFF2DD4BF),
  ),
  BluePalette(
    id: 'marino',
    name: 'Marino',
    primary: Color(0xFF1E40AF),
    secondary: Color(0xFF3B82F6),
  ),
  BluePalette(
    id: 'hielo',
    name: 'Hielo',
    primary: Color(0xFF38BDF8),
    secondary: Color(0xFFBAE6FD),
  ),
];

class ThemeNotifier extends Notifier<BluePalette> {
  static const String _prefsKey = 'blue_up_theme_palette_id';

  @override
  BluePalette build() {
    _loadSavedPalette();
    return kBluePalettes.first;
  }

  Future<void> _loadSavedPalette() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString(_prefsKey);
      if (savedId == null || savedId.isEmpty) return;
      final match = kBluePalettes.where((p) => p.id == savedId).firstOrNull;
      if (match != null && match.id != state.id) {
        state = match;
      }
    } catch (_) {
      // Ignore SharedPreferences read errors and keep default palette.
    }
  }

  Future<void> setPalette(BluePalette palette) async {
    state = palette;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, palette.id);
    } catch (_) {
      // Ignore SharedPreferences write errors.
    }
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, BluePalette>(
  ThemeNotifier.new,
);
