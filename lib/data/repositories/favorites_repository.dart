import '../../domain/models/channel.dart';
import '../services/local_storage_service.dart';

/// Repository managing locally persisted favorite channels.
class FavoritesRepository {
  const FavoritesRepository({required this._storage});

  final LocalStorageService _storage;

  List<Channel> getFavorites() => _storage.loadFavorites();

  Future<List<Channel>> toggleFavorite(Channel channel) async {
    final current = List<Channel>.from(_storage.loadFavorites());
    final index = current.indexWhere((c) => c.id == channel.id);
    if (index >= 0) {
      current.removeAt(index);
    } else {
      current.insert(0, channel);
    }
    await _storage.saveFavorites(current);
    return current;
  }

  Future<List<Channel>> replaceFavorites(List<Channel> updated) async {
    await _storage.saveFavorites(updated);
    return updated;
  }
}
