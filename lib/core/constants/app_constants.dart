class AppConstants {
  AppConstants._();

  static const String appName = 'Spotix';

  // Database
  static const String databaseName = 'spotix.db';
  static const int databaseVersion = 1;

  // Tables
  static const String tableFavorites = 'favorites';
  static const String tablePlaylists = 'playlists';
  static const String tablePlaylistSongs = 'playlist_songs';
  static const String tablePlayStats = 'play_stats';

  // Playback stats threshold
  static const Duration playCountThreshold = Duration(seconds: 15);
}
