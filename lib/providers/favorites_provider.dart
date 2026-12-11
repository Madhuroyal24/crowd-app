import 'package:flutter/material.dart';
import '../services/firestore_service.dart';

class FavoritesProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  final List<String> _favoriteLocationIds = ['venue_sbi_mg', 'venue_phoenix'];

  List<String> get favoriteLocationIds => _favoriteLocationIds;

  void setFavorites(List<String> favs) {
    _favoriteLocationIds.clear();
    _favoriteLocationIds.addAll(favs);
    notifyListeners();
  }

  bool isFavorite(String locationId) {
    return _favoriteLocationIds.contains(locationId);
  }

  Future<void> toggleFavorite(String uid, String locationId) async {
    final currentlyFav = isFavorite(locationId);
    if (currentlyFav) {
      _favoriteLocationIds.remove(locationId);
    } else {
      _favoriteLocationIds.add(locationId);
    }
    notifyListeners();

    try {
      if (uid.isNotEmpty && uid != 'anonymous') {
        await _firestoreService.toggleFavorite(uid, locationId, !currentlyFav);
      }
    } catch (_) {
      // Keep local state on error / offline
    }
  }
}
