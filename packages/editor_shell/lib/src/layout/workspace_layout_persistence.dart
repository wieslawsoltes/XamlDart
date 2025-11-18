import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'workspace_layout_state.dart';

typedef SharedPreferencesAsyncFactory = Future<SharedPreferences> Function();

abstract class WorkspaceLayoutPersistence {
  Future<WorkspaceLayoutState?> read(WorkspaceLayoutScope scope);

  Future<void> write(WorkspaceLayoutScope scope, WorkspaceLayoutState state);
}

class SharedPreferencesWorkspaceLayoutPersistence
    implements WorkspaceLayoutPersistence {
  SharedPreferencesWorkspaceLayoutPersistence({
    SharedPreferencesAsyncFactory? preferencesFactory,
  }) : _preferencesFactory =
            preferencesFactory ?? SharedPreferences.getInstance;

  final SharedPreferencesAsyncFactory _preferencesFactory;

  @override
  Future<WorkspaceLayoutState?> read(WorkspaceLayoutScope scope) async {
    final prefs = await _preferencesFactory();
    final raw = prefs.getString(_keyFor(scope));
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WorkspaceLayoutState.fromJson(decoded).withSanitizedBounds();
      }
    } catch (_) {
      // Swallow and fall through to returning null so corrupted prefs
      // don't crash the editor.
    }
    return null;
  }

  @override
  Future<void> write(
    WorkspaceLayoutScope scope,
    WorkspaceLayoutState state,
  ) async {
    final prefs = await _preferencesFactory();
    final payload = jsonEncode(state.toJson());
    await prefs.setString(_keyFor(scope), payload);
  }

  String _keyFor(WorkspaceLayoutScope scope) =>
      'workspace_layout/${scope.storageKey}';
}

class InMemoryWorkspaceLayoutPersistence implements WorkspaceLayoutPersistence {
  final Map<String, WorkspaceLayoutState> _store =
      <String, WorkspaceLayoutState>{};

  @override
  Future<WorkspaceLayoutState?> read(WorkspaceLayoutScope scope) async {
    return _store[scope.storageKey];
  }

  @override
  Future<void> write(
    WorkspaceLayoutScope scope,
    WorkspaceLayoutState state,
  ) async {
    _store[scope.storageKey] = state;
  }
}
