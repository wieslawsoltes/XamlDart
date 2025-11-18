import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import 'toolbox_persistence.dart';

@immutable
class ToolboxState {
  const ToolboxState({
    this.query = '',
    Set<String>? favoriteIds,
    List<String>? recentIds,
    this.isInitialized = false,
  })  : favoriteIds = favoriteIds ?? const <String>{},
        recentIds = recentIds ?? const <String>[];

  final String query;
  final Set<String> favoriteIds;
  final List<String> recentIds;
  final bool isInitialized;

  ToolboxState copyWith({
    String? query,
    Set<String>? favoriteIds,
    List<String>? recentIds,
    bool? isInitialized,
  }) {
    return ToolboxState(
      query: query ?? this.query,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      recentIds: recentIds ?? this.recentIds,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }
}

class ToolboxController extends StateNotifier<ToolboxState> {
  ToolboxController({
    required ToolboxPersistence persistence,
  })  : _persistence = persistence,
        super(const ToolboxState());

  final ToolboxPersistence _persistence;
  static const int _maxRecentItems = 8;

  Future<void> restore() async {
    final favorites = await _persistence.readFavoriteIds();
    final recents = await _persistence.readRecentIds();
    state = state.copyWith(
      favoriteIds: Set<String>.from(favorites),
      recentIds: List<String>.from(recents),
      isInitialized: true,
    );
  }

  void setQuery(String query) {
    if (query == state.query) {
      return;
    }
    state = state.copyWith(query: query);
  }

  Future<void> toggleFavorite(String itemId) async {
    final favorites = Set<String>.from(state.favoriteIds);
    if (favorites.contains(itemId)) {
      favorites.remove(itemId);
    } else {
      favorites.add(itemId);
    }
    state = state.copyWith(favoriteIds: Set<String>.unmodifiable(favorites));
    await _persistence.writeFavoriteIds(favorites);
  }

  Future<void> markUsed(String itemId) async {
    final current = List<String>.from(state.recentIds);
    current.remove(itemId);
    current.insert(0, itemId);
    if (current.length > _maxRecentItems) {
      current.removeRange(_maxRecentItems, current.length);
    }
    state = state.copyWith(recentIds: List<String>.unmodifiable(current));
    await _persistence.writeRecentIds(current);
  }

  Future<void> clearRecents() async {
    state = state.copyWith(recentIds: const <String>[]);
    await _persistence.writeRecentIds(const <String>[]);
  }

  bool isFavorite(String itemId) => state.favoriteIds.contains(itemId);
}

final toolboxPersistenceProvider = Provider<ToolboxPersistence>(
  (ref) => SharedPreferencesToolboxPersistence(),
);

final toolboxControllerProvider =
    StateNotifierProvider<ToolboxController, ToolboxState>(
  (ref) => ToolboxController(
    persistence: ref.watch(toolboxPersistenceProvider),
  ),
);
