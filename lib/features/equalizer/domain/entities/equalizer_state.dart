import 'package:flutter/foundation.dart';

@immutable
class EqualizerPreset {
  const EqualizerPreset({
    required this.name,
    required this.bandLevelsMb,
    this.bassBoostPercent = 0,
  });

  final String name;
  final List<int> bandLevelsMb;
  final int bassBoostPercent;

  static const String customName = 'Personalizado';

  static const List<EqualizerPreset> defaults = [
    EqualizerPreset(
      name: 'Normal',
      bandLevelsMb: [0, 0, 0, 0, 0],
      bassBoostPercent: 0,
    ),
    EqualizerPreset(
      name: 'Bajos',
      bandLevelsMb: [600, 400, 0, 0, 200],
      bassBoostPercent: 45,
    ),
    EqualizerPreset(
      name: 'Rock',
      bandLevelsMb: [500, 300, -100, 300, 500],
      bassBoostPercent: 20,
    ),
    EqualizerPreset(
      name: 'Pop',
      bandLevelsMb: [-100, 200, 500, 200, -100],
      bassBoostPercent: 15,
    ),
    EqualizerPreset(
      name: 'Voz',
      bandLevelsMb: [-300, 0, 400, 400, 100],
      bassBoostPercent: 0,
    ),
    EqualizerPreset(
      name: 'Electrónica',
      bandLevelsMb: [500, 300, 0, 200, 500],
      bassBoostPercent: 35,
    ),
    EqualizerPreset(
      name: 'Clásica',
      bandLevelsMb: [400, 200, -100, 300, 400],
      bassBoostPercent: 10,
    ),
  ];
}

@immutable
class EqualizerBandInfo {
  const EqualizerBandInfo({
    required this.numberOfBands,
    required this.minLevelMb,
    required this.maxLevelMb,
    required this.centerFreqsHz,
    required this.bassBoostSupported,
  });

  final int numberOfBands;
  final int minLevelMb;
  final int maxLevelMb;
  final List<int> centerFreqsHz;
  final bool bassBoostSupported;
}

@immutable
class EqualizerState {
  const EqualizerState({
    this.isEnabled = false,
    this.selectedPreset = 'Normal',
    this.bandLevelsMb = const [0, 0, 0, 0, 0],
    this.centerFreqsHz = const [60, 230, 910, 3600, 14000],
    this.minLevelMb = -1500,
    this.maxLevelMb = 1500,
    this.bassBoostPercent = 0,
    this.bassBoostSupported = true,
  });

  final bool isEnabled;
  final String selectedPreset;
  final List<int> bandLevelsMb;
  final List<int> centerFreqsHz;
  final int minLevelMb;
  final int maxLevelMb;
  final int bassBoostPercent;
  final bool bassBoostSupported;

  EqualizerState copyWith({
    bool? isEnabled,
    String? selectedPreset,
    List<int>? bandLevelsMb,
    List<int>? centerFreqsHz,
    int? minLevelMb,
    int? maxLevelMb,
    int? bassBoostPercent,
    bool? bassBoostSupported,
  }) {
    return EqualizerState(
      isEnabled: isEnabled ?? this.isEnabled,
      selectedPreset: selectedPreset ?? this.selectedPreset,
      bandLevelsMb: bandLevelsMb ?? this.bandLevelsMb,
      centerFreqsHz: centerFreqsHz ?? this.centerFreqsHz,
      minLevelMb: minLevelMb ?? this.minLevelMb,
      maxLevelMb: maxLevelMb ?? this.maxLevelMb,
      bassBoostPercent: bassBoostPercent ?? this.bassBoostPercent,
      bassBoostSupported: bassBoostSupported ?? this.bassBoostSupported,
    );
  }
}
