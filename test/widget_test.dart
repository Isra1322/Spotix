import 'package:flutter_test/flutter_test.dart';
import 'package:spotix/core/utils/duration_formatter.dart';
import 'package:spotix/features/songs/domain/entities/song_entity.dart';
import 'package:spotix/features/songs/domain/usecases/search_songs_usecase.dart';

void main() {
  group('DurationFormatter', () {
    test('formats minutes and seconds with zero padding', () {
      expect(DurationFormatter.formatDuration(const Duration(seconds: 5)), '0:05');
      expect(
        DurationFormatter.formatDuration(const Duration(minutes: 3, seconds: 42)),
        '3:42',
      );
    });

    test('formats hours when duration >= 1 hour', () {
      expect(
        DurationFormatter.formatDuration(
          const Duration(hours: 1, minutes: 4, seconds: 9),
        ),
        '1:04:09',
      );
    });
  });

  group('SearchSongsUseCase', () {
    const useCase = SearchSongsUseCase();
    const songs = [
      SongEntity(
        id: 1,
        title: 'Midnight City',
        artist: 'M83',
        album: 'Hurry Up',
        durationMs: 243000,
        uri: 'file:///1.mp3',
        dataPath: '/1.mp3',
      ),
      SongEntity(
        id: 2,
        title: 'Blinding Lights',
        artist: 'The Weeknd',
        album: 'After Hours',
        durationMs: 200000,
        uri: 'file:///2.mp3',
        dataPath: '/2.mp3',
      ),
    ];

    test('filters by title or artist case-insensitively', () {
      expect(useCase(songs, 'midnight').length, 1);
      expect(useCase(songs, 'weeknd').first.id, 2);
      expect(useCase(songs, '  ').length, 2);
    });
  });
}
