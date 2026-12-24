class DurationFormatter {
  DurationFormatter._();

  static String formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds < 0) return '0:00';

    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = totalSeconds.remainder(60).toString().padLeft(2, '0');

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
    }
    return '$minutes:$seconds';
  }

  static String formatMilliseconds(int milliseconds) {
    return formatDuration(Duration(milliseconds: milliseconds));
  }
}
