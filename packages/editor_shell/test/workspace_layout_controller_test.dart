import 'package:editor_shell/src/layout/workspace_layout_controller.dart';
import 'package:editor_shell/src/layout/workspace_layout_persistence.dart';
import 'package:editor_shell/src/layout/workspace_layout_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WorkspaceLayoutState', () {
    test('serializes to and from json', () {
      const state = WorkspaceLayoutState(
        toolboxWidth: 300,
        inspectorWidth: 420,
        canvasPreviewRatio: 0.55,
        bindingPanelRatio: 0.6,
      );
      final roundTrip = WorkspaceLayoutState.fromJson(state.toJson());
      expect(roundTrip, state);
    });

    test('clamps values that fall outside allowed bounds', () {
      const state = WorkspaceLayoutState();
      final updated = state.copyWith(
        toolboxWidth: 9999,
        inspectorWidth: 12,
        canvasPreviewRatio: -0.1,
        bindingPanelRatio: 20,
      );

      expect(updated.toolboxWidth, WorkspaceLayoutState.maxToolboxWidth);
      expect(updated.inspectorWidth, WorkspaceLayoutState.minInspectorWidth);
      expect(updated.canvasPreviewRatio, WorkspaceLayoutState.minPaneFraction);
      expect(updated.bindingPanelRatio, WorkspaceLayoutState.maxPaneFraction);
    });
  });

  group('WorkspaceLayoutController', () {
    test('persists updates per scope', () async {
      final persistence = InMemoryWorkspaceLayoutPersistence();
      final controller = WorkspaceLayoutController(
        persistence: persistence,
      );

      await controller.setToolboxWidth(250);
      await controller.setCanvasPreviewRatio(0.3);

      final restored = WorkspaceLayoutController(
        persistence: persistence,
      );
      await restored.restoreScope(controller.scope);

      expect(restored.state.toolboxWidth, controller.state.toolboxWidth);
      expect(
        restored.state.canvasPreviewRatio,
        controller.state.canvasPreviewRatio,
      );
    });

    test('resetToDefaults overwrites persisted layout', () async {
      final persistence = InMemoryWorkspaceLayoutPersistence();
      final controller = WorkspaceLayoutController(
        persistence: persistence,
      );

      await controller.setInspectorWidth(520);
      await controller.resetToDefaults();
      expect(controller.state, const WorkspaceLayoutState());

      final reader = WorkspaceLayoutController(
        persistence: persistence,
      );
      await reader.restoreScope(controller.scope);
      expect(reader.state, const WorkspaceLayoutState());
    });
  });
}
