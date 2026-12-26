import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_provider.dart';

@immutable
class SleepTimerState {
  const SleepTimerState({
    this.remaining,
    this.stopAtEndOfTrack = false,
  });

  final Duration? remaining;
  final bool stopAtEndOfTrack;

  bool get isActive => remaining != null || stopAtEndOfTrack;

  String get formattedRemaining {
    final dur = remaining;
    if (dur == null) return '';
    final totalSeconds = dur.inSeconds.clamp(0, 86400);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SleepTimerState &&
        other.remaining == remaining &&
        other.stopAtEndOfTrack == stopAtEndOfTrack;
  }

  @override
  int get hashCode => Object.hash(remaining, stopAtEndOfTrack);
}

class SleepTimerNotifier extends Notifier<SleepTimerState> {
  Timer? _timer;

  @override
  SleepTimerState build() {
    ref.listen<int?>(
      playerControllerProvider.select((s) => s.currentSong?.id),
      (prevId, nextId) {
        if (!state.stopAtEndOfTrack) return;
        if (prevId != null && nextId != null && prevId != nextId) {
          _pauseAndReset();
        }
      },
    );

    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });

    return const SleepTimerState();
  }

  void startTimer(Duration duration) {
    _timer?.cancel();
    if (duration <= Duration.zero) {
      state = const SleepTimerState();
      return;
    }

    state = SleepTimerState(remaining: duration, stopAtEndOfTrack: false);

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state.remaining;
      if (current == null) {
        _timer?.cancel();
        return;
      }

      final next = current - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        _pauseAndReset();
      } else {
        state = SleepTimerState(remaining: next, stopAtEndOfTrack: false);
      }
    });
  }

  void setStopAtEndOfTrack() {
    _timer?.cancel();
    _timer = null;
    state = const SleepTimerState(stopAtEndOfTrack: true);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    state = const SleepTimerState();
  }

  void _pauseAndReset() {
    _timer?.cancel();
    _timer = null;
    state = const SleepTimerState();
    ref.read(playerRepositoryProvider).pause();
  }
}

final sleepTimerProvider =
    NotifierProvider<SleepTimerNotifier, SleepTimerState>(
  SleepTimerNotifier.new,
);
