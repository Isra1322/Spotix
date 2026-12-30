import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/equalizer_state.dart';

abstract interface class EqualizerLocalDataSource {
  Future<EqualizerState> loadSavedState();
  Future<void> saveState(EqualizerState state);
  Future<bool> attachSession(int sessionId);
  Future<void> setEnabled(bool enabled);
  Future<void> setBandLevel(int band, int levelMb);
  Future<void> setBassBoost(int strength);
  Future<EqualizerBandInfo?> getBandInfo();
}

class EqualizerLocalDataSourceImpl implements EqualizerLocalDataSource {
  static const MethodChannel _channel =
      MethodChannel(AppConstants.equalizerChannel);

  static const String _keyEnabled = 'spotix_eq_enabled';
  static const String _keyPreset = 'spotix_eq_preset';
  static const String _keyBands = 'spotix_eq_bands';
  static const String _keyBassBoost = 'spotix_eq_bass_boost';

  @override
  Future<EqualizerState> loadSavedState() async {
    final prefs = await SharedPreferences.getInstance();
    final isEnabled = prefs.getBool(_keyEnabled) ?? false;
    final selectedPreset = prefs.getString(_keyPreset) ?? 'Normal';
    final bassBoostPercent =
        (prefs.getInt(_keyBassBoost) ?? 0).clamp(0, 100);

    var bandLevels = const [0, 0, 0, 0, 0];
    final rawBands = prefs.getString(_keyBands);
    if (rawBands != null && rawBands.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawBands);
        if (decoded is List) {
          bandLevels = decoded
              .map((e) => (e is num ? e.toInt() : 0).clamp(-1500, 1500))
              .toList();
        }
      } catch (_) {}
    }

    if (bandLevels.isEmpty) {
      bandLevels = const [0, 0, 0, 0, 0];
    }

    return EqualizerState(
      isEnabled: isEnabled,
      selectedPreset: selectedPreset,
      bandLevelsMb: bandLevels,
      bassBoostPercent: bassBoostPercent,
    );
  }

  @override
  Future<void> saveState(EqualizerState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, state.isEnabled);
    await prefs.setString(_keyPreset, state.selectedPreset);
    await prefs.setString(_keyBands, jsonEncode(state.bandLevelsMb));
    await prefs.setInt(_keyBassBoost, state.bassBoostPercent);
  }

  @override
  Future<bool> attachSession(int sessionId) async {
    if (!Platform.isAndroid || sessionId <= 0) return false;
    try {
      final attached = await _channel.invokeMethod<bool>(
        'attachSession',
        <String, dynamic>{'sessionId': sessionId},
      );
      return attached ?? false;
    } catch (e) {
      debugPrint('SpotixEq attachSession error: $e');
      return false;
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setEnabled',
        <String, dynamic>{'enabled': enabled},
      );
    } catch (e) {
      debugPrint('SpotixEq setEnabled error: $e');
    }
  }

  @override
  Future<void> setBandLevel(int band, int levelMb) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setBandLevel',
        <String, dynamic>{'band': band, 'level': levelMb},
      );
    } catch (e) {
      debugPrint('SpotixEq setBandLevel error: $e');
    }
  }

  @override
  Future<void> setBassBoost(int strength) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setBassBoost',
        <String, dynamic>{'strength': strength},
      );
    } catch (e) {
      debugPrint('SpotixEq setBassBoost error: $e');
    }
  }

  @override
  Future<EqualizerBandInfo?> getBandInfo() async {
    if (!Platform.isAndroid) return null;
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getBandInfo');
      if (result == null) return null;

      final numBands = (result['numberOfBands'] as num?)?.toInt() ?? 5;
      final minLevel = (result['minLevel'] as num?)?.toInt() ?? -1500;
      final maxLevel = (result['maxLevel'] as num?)?.toInt() ?? 1500;
      final rawFreqs = result['centerFreqs'] as List<dynamic>? ?? const [];
      final centerFreqs = rawFreqs
          .map((e) => (e as num).toInt())
          .toList();
      final bassBoostSupported =
          result['bassBoostSupported'] as bool? ?? true;

      return EqualizerBandInfo(
        numberOfBands: numBands,
        minLevelMb: minLevel,
        maxLevelMb: maxLevel,
        centerFreqsHz: centerFreqs.isNotEmpty
            ? centerFreqs
            : const [60, 230, 910, 3600, 14000],
        bassBoostSupported: bassBoostSupported,
      );
    } catch (e) {
      debugPrint('SpotixEq getBandInfo error: $e');
      return null;
    }
  }
}
