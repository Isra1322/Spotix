class AppConstants {
  AppConstants._();

  static const String appName = 'Spotix';

  // Database
  static const String databaseName = 'spotix.db';
  static const int databaseVersion = 2;

  // Tables
  static const String tableFavorites = 'favorites';
  static const String tablePlaylists = 'playlists';
  static const String tablePlaylistSongs = 'playlist_songs';
  static const String tablePlayStats = 'play_stats';
  static const String tableCustomArtworks = 'custom_artworks';

  // Playback stats threshold
  static const Duration playCountThreshold = Duration(seconds: 15);

  // Native channels
  static const String mediaStoreChannel = 'com.example.spotix/media_store';
  static const String shareChannel = 'com.example.spotix/share';
  static const String newpipeChannel = 'com.example.spotix/newpipe';
}
