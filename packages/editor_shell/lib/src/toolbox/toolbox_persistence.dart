import 'package:shared_preferences/shared_preferences.dart';

typedef SharedPreferencesAsyncFactory = Future<SharedPreferences> Function();

abstract class ToolboxPersistence {
  Future<Set<String>> readFavoriteIds();

  Future<List<String>> readRecentIds();

  Future<void> writeFavoriteIds(Set<String> favorites);

  Future<void> writeRecentIds(List<String> recents);
}

class SharedPreferencesToolboxPersistence implements ToolboxPersistence {
  SharedPreferencesToolboxPersistence({
    SharedPreferencesAsyncFactory? preferencesFactory,
  }) : _preferencesFactory =
            preferencesFactory ?? SharedPreferences.getInstance;

  static const String _favoriteKey = 'toolbox/favorites';
  static const String _recentKey = 'toolbox/recents';

  final SharedPreferencesAsyncFactory _preferencesFactory;

  @override
  Future<Set<String>> readFavoriteIds() async {
    final prefs = await _preferencesFactory();
    final values = prefs.getStringList(_favoriteKey);
    return values == null ? <String>{} : values.toSet();
  }

  @override
  Future<List<String>> readRecentIds() async {
    final prefs = await _preferencesFactory();
    final values = prefs.getStringList(_recentKey);
    return values == null ? <String>[] : List<String>.from(values);
  }

  @override
  Future<void> writeFavoriteIds(Set<String> favorites) async {
    final prefs = await _preferencesFactory();
    await prefs.setStringList(_favoriteKey, favorites.toList());
  }

  @override
  Future<void> writeRecentIds(List<String> recents) async {
    final prefs = await _preferencesFactory();
    await prefs.setStringList(_recentKey, recents);
  }
}

class InMemoryToolboxPersistence implements ToolboxPersistence {
  final Set<String> _favorites = <String>{};
  final List<String> _recents = <String>[];

  @override
  Future<Set<String>> readFavoriteIds() async => Set<String>.from(_favorites);

  @override
  Future<List<String>> readRecentIds() async => List<String>.from(_recents);

  @override
  Future<void> writeFavoriteIds(Set<String> favorites) async {
    _favorites
      ..clear()
      ..addAll(favorites);
  }

  @override
  Future<void> writeRecentIds(List<String> recents) async {
    _recents
      ..clear()
      ..addAll(recents);
  }
}
