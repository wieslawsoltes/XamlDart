import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'workspace_layout_persistence.dart';
import 'workspace_layout_state.dart';

class WorkspaceLayoutController extends StateNotifier<WorkspaceLayoutState> {
  WorkspaceLayoutController({
    required WorkspaceLayoutPersistence persistence,
    WorkspaceLayoutScope initialScope = WorkspaceLayoutScope.localFallback,
  })  : _persistence = persistence,
        _scope = initialScope,
        super(const WorkspaceLayoutState());

  final WorkspaceLayoutPersistence _persistence;
  WorkspaceLayoutScope _scope;

  WorkspaceLayoutScope get scope => _scope;

  Future<void> restoreScope(WorkspaceLayoutScope scope) async {
    _scope = scope;
    final snapshot = await _persistence.read(scope);
    if (snapshot != null) {
      state = snapshot.withSanitizedBounds();
    } else {
      state = const WorkspaceLayoutState();
    }
  }

  Future<void> setToolboxWidth(double width) => _mutate(
        state.copyWith(toolboxWidth: width),
      );

  Future<void> setInspectorWidth(double width) => _mutate(
        state.copyWith(inspectorWidth: width),
      );

  Future<void> setCanvasPreviewRatio(double ratio) => _mutate(
        state.copyWith(canvasPreviewRatio: ratio),
      );

  Future<void> setBindingPanelRatio(double ratio) => _mutate(
        state.copyWith(bindingPanelRatio: ratio),
      );

  Future<void> resetToDefaults() => _mutate(const WorkspaceLayoutState());

  Future<void> _mutate(WorkspaceLayoutState next) async {
    if (next == state) {
      return;
    }
    state = next;
    await _persistence.write(_scope, state);
  }
}

final workspaceLayoutPersistenceProvider = Provider<WorkspaceLayoutPersistence>(
  (ref) => SharedPreferencesWorkspaceLayoutPersistence(),
);

final workspaceLayoutControllerProvider =
    StateNotifierProvider<WorkspaceLayoutController, WorkspaceLayoutState>(
  (ref) => WorkspaceLayoutController(
    persistence: ref.watch(workspaceLayoutPersistenceProvider),
  ),
);
