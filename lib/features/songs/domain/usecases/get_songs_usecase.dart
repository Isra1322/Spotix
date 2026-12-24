import '../entities/song_entity.dart';
import '../repositories/songs_repository.dart';

class GetSongsUseCase {
  const GetSongsUseCase(this._repository);

  final SongsRepository _repository;

  Future<List<SongEntity>> call({bool hideShortAndWhatsappAudio = false}) {
    return _repository.getAllSongs(
      hideShortAndWhatsappAudio: hideShortAndWhatsappAudio,
    );
  }
}
