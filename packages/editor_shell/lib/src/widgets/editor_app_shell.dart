import 'dart:math' as math;

import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

import '../canvas/canvas_device.dart';
import '../canvas/canvas_device.dart';
import '../canvas/drop_intent.dart';
import '../canvas/transform_service.dart';
import '../layout/workspace_divider.dart';
import '../layout/workspace_layout_controller.dart';
import '../layout/workspace_layout_state.dart';
import '../state/runtime_state_synchronizer.dart';
import '../toolbox/toolbox_controller.dart';
import '../toolbox/toolbox_models.dart';
import 'binding_inspector.dart';
import 'binding_panel.dart';
import 'property_grid_panel.dart';
import 'toolbox_panel.dart';
import 'xaml_text_editor.dart';

const _workspaceScope = WorkspaceLayoutScope(
  userId: 'local',
  projectId: 'sample_document',
);

const _kDefaultRegistryAsset = 'assets/registry/flutter_core.json';
const _kDefaultRegistrySpec =
    'package:editor_app/assets/registry/flutter_core.json';

const double _kMinSplitExtent = 160;
const double _kMinCanvasZoom = 0.4;
const double _kMaxCanvasZoom = 2.5;

class EditorAppShell extends ConsumerStatefulWidget {
  const EditorAppShell({super.key});

  @override
  ConsumerState<EditorAppShell> createState() => _EditorAppShellState();
}

class _EditorAppShellState extends ConsumerState<EditorAppShell> {
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (_bootstrapped) {
      return;
    }
    _bootstrapped = true;
    await Future.wait<void>([
      ref.read(documentServiceProvider.notifier).loadFromText(_sampleDocument),
      _loadWidgetRegistry(),
      ref
          .read(workspaceLayoutControllerProvider.notifier)
          .restoreScope(_workspaceScope),
      ref.read(toolboxControllerProvider.notifier).restore(),
    ]);
  }

  Future<void> _loadWidgetRegistry() async {
    final schemaState = ref.read(schemaServiceProvider);
    if (schemaState.hasRegistry) {
      return;
    }
    final schemaService = ref.read(schemaServiceProvider.notifier);
    try {
      final json = await rootBundle.loadString(_kDefaultRegistryAsset);
      await schemaService.loadRegistryFromJson(
        json,
        relativeTo: Uri.parse(_kDefaultRegistrySpec),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor_shell',
          informationCollector: () sync* {
            yield DiagnosticsNode.message(
              'while loading widget registry asset $_kDefaultRegistryAsset',
            );
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final documentState = ref.watch(documentServiceProvider);
    final layout = ref.watch(workspaceLayoutControllerProvider);
    final selection = ref.watch(selectionServiceProvider);
    final layoutController =
        ref.read(workspaceLayoutControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter XAML Editor'),
        actions: [
          IconButton(
            tooltip: 'Reload sample',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref
                .read(documentServiceProvider.notifier)
                .loadFromText(_sampleDocument),
          ),
          IconButton(
            tooltip: 'Clear selection',
            icon: const Icon(Icons.clear_all),
            onPressed: () =>
                ref.read(selectionServiceProvider.notifier).clear(),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: _buildBreadcrumbBar(selection),
        ),
      ),
      body: Column(
        children: [
          _WorkspaceCommandBar(
            onResetLayout: layoutController.resetToDefaults,
          ),
          const Divider(height: 1, thickness: 1),
          Expanded(
            child: _WorkspaceBody(
              documentState: documentState,
              selection: selection,
              layout: layout,
              layoutController: layoutController,
              onSelectNode: (id) =>
                  ref.read(selectionServiceProvider.notifier).selectNode(id),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbBar(SelectionState selection) {
    final breadcrumbs = selection.breadcrumbs;

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        alignment: Alignment.centerLeft,
        child: breadcrumbs.isEmpty
            ? Text(
                'No selection',
                style: Theme.of(context).textTheme.bodySmall,
              )
            : Wrap(
                spacing: 8,
                runSpacing: 4,
                children: breadcrumbs
                    .map(
                      (crumb) => ActionChip(
                        label: Text(crumb.displayName),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => ref
                            .read(selectionServiceProvider.notifier)
                            .selectNode(crumb.id),
                      ),
                    )
                    .toList(),
              ),
      ),
    );
  }
}

class _WorkspaceCommandBar extends StatelessWidget {
  const _WorkspaceCommandBar({
    this.onResetLayout,
  });

  final Future<void> Function()? onResetLayout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            FilledButton.tonalIcon(
              icon: const Icon(Icons.window_outlined),
              label: const Text('Reset layout'),
              onPressed: onResetLayout == null
                  ? null
                  : () {
                      onResetLayout!.call();
                    },
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'Drag the dividers to resize panes. Layout saves automatically per project.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceBody extends StatelessWidget {
  const _WorkspaceBody({
    required this.documentState,
    required this.selection,
    required this.layout,
    required this.layoutController,
    required this.onSelectNode,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final WorkspaceLayoutState layout;
  final WorkspaceLayoutController layoutController;
  final ValueChanged<String> onSelectNode;

  @override
  Widget build(BuildContext context) {
    final outline = documentState.outline;
    final background = Theme.of(context).colorScheme.surface;

    return DecoratedBox(
      decoration: BoxDecoration(color: background),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: layout.toolboxWidth,
            child: ToolboxPanel(
              outline: outline,
              selection: selection,
              onSelectNode: onSelectNode,
            ),
          ),
          WorkspaceDivider(
            axis: Axis.vertical,
            onDragUpdate: (delta) =>
                layoutController.setToolboxWidth(layout.toolboxWidth + delta),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _CenterPane(
                documentState: documentState,
                selection: selection,
                layout: layout,
                layoutController: layoutController,
              ),
            ),
          ),
          WorkspaceDivider(
            axis: Axis.vertical,
            onDragUpdate: (delta) => layoutController
                .setInspectorWidth(layout.inspectorWidth - delta),
          ),
          SizedBox(
            width: layout.inspectorWidth,
            child: _InspectorPane(
              documentState: documentState,
              selection: selection,
              layout: layout,
              layoutController: layoutController,
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterPane extends ConsumerStatefulWidget {
  const _CenterPane({
    required this.documentState,
    required this.selection,
    required this.layout,
    required this.layoutController,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final WorkspaceLayoutState layout;
  final WorkspaceLayoutController layoutController;

  @override
  ConsumerState<_CenterPane> createState() => _CenterPaneState();
}

class _CenterPaneState extends ConsumerState<_CenterPane> {
  final TransformationController _transformController =
      TransformationController();
  final GlobalKey _deviceSurfaceKey = GlobalKey();
  final FocusNode _canvasFocusNode = FocusNode();
  final CanvasTransformService _transformService = CanvasTransformService();
  _DropPreview? _dropPreview;
  CanvasDeviceProfile _device = CanvasDeviceProfiles.phone;
  double _zoom = 1;
  bool _showSafeArea = true;
  bool _showGuides = true;
  bool _showRulers = true;
  bool _snapToGuides = true;
  bool _showOverlayHandles = true;

  @override
  void initState() {
    super.initState();
    _syncTransform();
  }

  @override
  void dispose() {
    _transformController.dispose();
    _canvasFocusNode.dispose();
    _transformService.dispose();
    super.dispose();
  }

  void _syncTransform() {
    _transformController.value = Matrix4.identity()..scale(_zoom);
  }

  void _setZoom(double zoom) {
    final clamped = zoom.clamp(_kMinCanvasZoom, _kMaxCanvasZoom);
    if (clamped == _zoom) {
      return;
    }
    setState(() {
      _zoom = clamped;
      _syncTransform();
    });
  }

  void _handleDragHover(
    ToolboxDragPayload? payload,
    Offset? localPosition,
    Size? surfaceSize,
  ) {
    if (payload == null || localPosition == null || surfaceSize == null) {
      if (_dropPreview != null) {
        setState(() => _dropPreview = null);
      }
      return;
    }
    final intent = computeDropIntent(
      outline: widget.documentState.outline,
      localDy: localPosition.dy,
      surfaceHeight: surfaceSize.height,
    );
    final targetName = intent.target?.displayName ?? 'root';
    final opDescription = _describeOperation(intent.operation, targetName);
    final message = intent.isValid
        ? 'Drop ${payload.displayName} $opDescription'
        : 'Cannot drop ${payload.displayName} $opDescription';
    setState(
      () => _dropPreview = _DropPreview(
        intent: intent,
        payloadName: payload.displayName,
        message: message,
        targetName: targetName,
      ),
    );
  }

  Future<void> _handleDrop(
    ToolboxDragPayload payload,
    Offset localPosition,
    Size surfaceSize,
  ) async {
    final intent = computeDropIntent(
      outline: widget.documentState.outline,
      localDy: localPosition.dy,
      surfaceHeight: surfaceSize.height,
    );
    setState(() => _dropPreview = null);
    if (!mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final targetName = intent.target?.displayName ?? 'root';
    final opDescription = _describeOperation(intent.operation, targetName);
    final failureMessage = await _executeDropIntent(intent, payload);
    if (!mounted) {
      return;
    }
    if (failureMessage == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Inserted ${payload.displayName} $opDescription.'),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(failureMessage),
        ),
      );
    }
  }

  void _clearDropPreview() {
    if (_dropPreview == null) {
      return;
    }
    setState(() => _dropPreview = null);
  }

  String _describeOperation(DropIntentOperation operation, String targetName) {
    switch (operation) {
      case DropIntentOperation.insertBefore:
        return 'before $targetName';
      case DropIntentOperation.insertAfter:
        return 'after $targetName';
      case DropIntentOperation.addChild:
        return 'inside $targetName';
    }
  }

  Future<String?> _executeDropIntent(
    DropIntentResult intent,
    ToolboxDragPayload payload,
  ) async {
    if (!intent.isValid) {
      final targetName = intent.target?.displayName ?? 'root';
      return 'Drop rejected — ${_describeOperation(intent.operation, targetName)} is not supported yet.';
    }
    final snapshot = widget.documentState.snapshot;
    if (snapshot == null) {
      return 'Document is not loaded yet.';
    }
    final registry = ref.read(widgetRegistryProvider);
    if (registry == null) {
      return 'Widget registry is unavailable.';
    }
    final blueprint = _buildBlueprint(registry, payload);
    if (blueprint == null) {
      return 'Unable to resolve ${payload.displayName} from the widget registry.';
    }
    final insertionHint = _resolveInsertionHint(intent, snapshot, registry);
    if (insertionHint == null) {
      return 'No valid insertion point for ${payload.displayName}.';
    }
    try {
      final update = await ref.read(commandServiceProvider).run(
            InsertElementCommand(
              parentId: insertionHint.parentId,
              index: insertionHint.index,
              blueprint: blueprint,
            ),
          );
      await ref
          .read(toolboxControllerProvider.notifier)
          .markUsed(payload.itemId);
      final anchor = update.anchorNodeId;
      if (anchor != null) {
        ref.read(selectionServiceProvider.notifier).selectNode(anchor);
      }
      return null;
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor_shell',
          informationCollector: () sync* {
            yield DiagnosticsNode.message(
              'while inserting ${payload.displayName} via drag/drop.',
            );
          },
        ),
      );
      return 'Failed to insert ${payload.displayName}.';
    }
  }

  ElementBlueprint? _buildBlueprint(
    dart2xaml.WidgetRegistry registry,
    ToolboxDragPayload payload,
  ) {
    final metadata = registry.widgets[payload.itemId];
    if (metadata == null) {
      return null;
    }
    final namespaceUri = _namespaceFromQualifiedId(payload.itemId) ??
        registry.namespaces.first.uri;
    final namespace = registry.namespaces.firstWhere(
      (ns) => ns.uri == namespaceUri,
      orElse: () => const dart2xaml.WidgetNamespace(
        prefix: '',
        uri: '',
        importUri: '',
      ),
    );
    return ElementBlueprint(
      name: metadata.tagName,
      namespaceUri: namespaceUri,
      namespacePrefix: namespace.prefix.isEmpty ? null : namespace.prefix,
    );
  }

  _DropInsertionHint? _resolveInsertionHint(
    DropIntentResult intent,
    DocumentSnapshot snapshot,
    dart2xaml.WidgetRegistry registry,
  ) {
    final ast = snapshot.ast;
    final target = intent.target;
    if (target == null) {
      return _DropInsertionHint(parentId: ast.rootId);
    }
    final targetNode = ast.nodeById(target.id);
    if (targetNode == null) {
      return null;
    }
    switch (intent.operation) {
      case DropIntentOperation.addChild:
        final element = targetNode.element;
        if (element == null) {
          return null;
        }
        if (!_canAcceptChildren(element, registry)) {
          return null;
        }
        return _DropInsertionHint(parentId: target.id);
      case DropIntentOperation.insertBefore:
        final parentId = ast.parentIdOf(target.id);
        if (parentId == null) {
          return _DropInsertionHint(parentId: target.id, index: 0);
        }
        final siblings = ast.childIdsOf(parentId).toList();
        final siblingIndex = siblings.indexOf(target.id);
        return _DropInsertionHint(
          parentId: parentId,
          index: siblingIndex == -1 ? 0 : siblingIndex,
        );
      case DropIntentOperation.insertAfter:
        final parentId = ast.parentIdOf(target.id);
        if (parentId == null) {
          final childCount = ast.childIdsOf(target.id).length;
          return _DropInsertionHint(parentId: target.id, index: childCount);
        }
        final siblings = ast.childIdsOf(parentId).toList();
        final siblingIndex = siblings.indexOf(target.id);
        return _DropInsertionHint(
          parentId: parentId,
          index: siblingIndex == -1 ? null : siblingIndex + 1,
        );
    }
  }

  String? _namespaceFromQualifiedId(String id) {
    final separator = id.indexOf('::');
    if (separator == -1) {
      return null;
    }
    return id.substring(0, separator);
  }

  bool _canAcceptChildren(
    dart2xaml.ElementNode element,
    dart2xaml.WidgetRegistry registry,
  ) {
    final metadata = registry.lookup(element.namespaceUri, element.name);
    if (metadata == null) {
      return true;
    }
    return metadata.canAcceptChildren;
  }

  void _handleKeyboardAction(
    String description, {
    CanvasTransformCommand? command,
  }) {
    final targetId = widget.selection.primaryId;
    if (command != null) {
      if (targetId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select a node to transform.')),
        );
        return;
      }
      final resolved = command.copyWith(targetId: targetId);
      _transformService.applyTransform(resolved);
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(description)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final documentState = widget.documentState;
    final selection = widget.selection;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalHeight = constraints.maxHeight;
        if (!totalHeight.isFinite || totalHeight <= 0) {
          return const SizedBox.shrink();
        }

        final canvasHeight = _resolveSplitHeight(
          totalExtent: totalHeight,
          ratio: widget.layout.canvasPreviewRatio,
        );
        final previewHeight = math.max(0.0, totalHeight - canvasHeight);

        return Column(
          children: [
            SizedBox(
              height: canvasHeight,
              child: _PaneCard(
                child: Column(
                  children: [
                    _DesignCanvasToolbar(
                      device: _device,
                      zoom: _zoom,
                      showGuides: _showGuides,
                      showSafeArea: _showSafeArea,
                      showRulers: _showRulers,
                      snapToGuides: _snapToGuides,
                      showHandles: _showOverlayHandles,
                      onDeviceChanged: (device) =>
                          setState(() => _device = device),
                      onZoomChanged: _setZoom,
                      onToggleSafeArea: (value) =>
                          setState(() => _showSafeArea = value),
                      onToggleGuides: (value) =>
                          setState(() => _showGuides = value),
                      onToggleRulers: (value) =>
                          setState(() => _showRulers = value),
                      onToggleSnapping: (value) =>
                          setState(() => _snapToGuides = value),
                      onToggleHandles: (value) =>
                          setState(() => _showOverlayHandles = value),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: Focus(
                        focusNode: _canvasFocusNode,
                        autofocus: true,
                        child: CallbackShortcuts(
                          bindings: <ShortcutActivator, VoidCallback>{
                            const SingleActivator(LogicalKeyboardKey.arrowUp):
                                () => _handleKeyboardAction(
                                      'Nudged selection up 1px.',
                                      command: CanvasTransformCommand(
                                        type: CanvasTransformType.move,
                                        targetId: '',
                                        offset: const Offset(0, -1),
                                      ),
                                    ),
                            const SingleActivator(LogicalKeyboardKey.arrowDown):
                                () => _handleKeyboardAction(
                                      'Nudged selection down 1px.',
                                      command: CanvasTransformCommand(
                                        type: CanvasTransformType.move,
                                        targetId: '',
                                        offset: const Offset(0, 1),
                                      ),
                                    ),
                            const SingleActivator(LogicalKeyboardKey.arrowLeft):
                                () => _handleKeyboardAction(
                                      'Nudged selection left 1px.',
                                      command: CanvasTransformCommand(
                                        type: CanvasTransformType.move,
                                        targetId: '',
                                        offset: const Offset(-1, 0),
                                      ),
                                    ),
                            const SingleActivator(
                                    LogicalKeyboardKey.arrowRight):
                                () => _handleKeyboardAction(
                                      'Nudged selection right 1px.',
                                      command: CanvasTransformCommand(
                                        type: CanvasTransformType.move,
                                        targetId: '',
                                        offset: const Offset(1, 0),
                                      ),
                                    ),
                            const SingleActivator(
                              LogicalKeyboardKey.arrowUp,
                              shift: true,
                            ): () => _handleKeyboardAction(
                                  'Nudged up 10px (Shift+Arrow).',
                                  command: CanvasTransformCommand(
                                    type: CanvasTransformType.move,
                                    targetId: '',
                                    offset: const Offset(0, -10),
                                  ),
                                ),
                            const SingleActivator(
                              LogicalKeyboardKey.arrowDown,
                              shift: true,
                            ): () => _handleKeyboardAction(
                                  'Nudged down 10px (Shift+Arrow).',
                                  command: CanvasTransformCommand(
                                    type: CanvasTransformType.move,
                                    targetId: '',
                                    offset: const Offset(0, 10),
                                  ),
                                ),
                            const SingleActivator(
                              LogicalKeyboardKey.keyD,
                              meta: true,
                            ): () => _handleKeyboardAction(
                                  'Duplicated selection (⌘+D).',
                                ),
                            const SingleActivator(
                              LogicalKeyboardKey.keyD,
                              control: true,
                            ): () => _handleKeyboardAction(
                                'Duplicated selection (Ctrl+D).'),
                          },
                          child: _DesignCanvasViewport(
                            documentState: documentState,
                            selection: selection,
                            device: _device,
                            showSafeArea: _showSafeArea,
                            showGuides: _showGuides,
                            showRulers: _showRulers,
                            snapToGuides: _snapToGuides,
                            showHandles: _showOverlayHandles,
                            zoom: _zoom,
                            controller: _transformController,
                            onZoomInteraction: (value) => _setZoom(value),
                            deviceKey: _deviceSurfaceKey,
                            dropPreview: _dropPreview,
                            onDragHover: _handleDragHover,
                            onDragLeave: _clearDropPreview,
                            onDrop: _handleDrop,
                            onKeyboardCommand: (message) =>
                                _handleKeyboardAction(message),
                            transformService: _transformService,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: WorkspaceDivider(
                axis: Axis.horizontal,
                onDragUpdate: (delta) {
                  final minExtent = _effectiveMinExtent(totalHeight);
                  final nextHeight = _clampExtent(
                    widget.layout.canvasPreviewRatio * totalHeight + delta,
                    minExtent,
                    totalHeight - minExtent,
                  );
                  if (totalHeight <= 0) {
                    return;
                  }
                  widget.layoutController
                      .setCanvasPreviewRatio(nextHeight / totalHeight);
                },
              ),
            ),
            SizedBox(
              height: previewHeight,
              child: _PaneCard(
                child: _PreviewPane(
                  documentState: documentState,
                  selection: selection,
                  device: _device,
                  bindingInspectorBuilder: () => BindingInspectorSheet(
                    selection: selection,
                    documentState: documentState,
                  ),
                  transformService: _transformService,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InspectorPane extends StatelessWidget {
  const _InspectorPane({
    required this.documentState,
    required this.selection,
    required this.layout,
    required this.layoutController,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final WorkspaceLayoutState layout;
  final WorkspaceLayoutController layoutController;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          left: BorderSide(
            color: colorScheme.outlineVariant.withOpacity(0.6),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalHeight = constraints.maxHeight;
          if (!totalHeight.isFinite || totalHeight <= 0) {
            return const SizedBox.shrink();
          }

          final propertyHeight = _resolveSplitHeight(
            totalExtent: totalHeight,
            ratio: layout.bindingPanelRatio,
          );
          final bindingsHeight = math.max(0.0, totalHeight - propertyHeight);

          return Column(
            children: [
              SizedBox(
                height: propertyHeight,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: LayoutBuilder(
                    builder: (context, boxConstraints) {
                      final propertyGrid = PropertyGridPanel(
                        documentState: documentState,
                        selection: selection,
                      );
                      const editor = XamlTextEditorPanel();
                      final isNarrow = boxConstraints.maxWidth < 560;
                      if (isNarrow) {
                        return Column(
                          children: [
                            Expanded(
                              flex: 3,
                              child: propertyGrid,
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              flex: 2,
                              child: editor,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: propertyGrid,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: editor,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              WorkspaceDivider(
                axis: Axis.horizontal,
                onDragUpdate: (delta) {
                  final minExtent = _effectiveMinExtent(totalHeight);
                  final nextHeight = _clampExtent(
                    layout.bindingPanelRatio * totalHeight + delta,
                    minExtent,
                    totalHeight - minExtent,
                  );
                  if (totalHeight <= 0) {
                    return;
                  }
                  layoutController
                      .setBindingPanelRatio(nextHeight / totalHeight);
                },
              ),
              SizedBox(
                height: bindingsHeight,
                child: BindingPanel(
                  documentState: documentState,
                  selection: selection,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DesignCanvasToolbar extends StatelessWidget {
  const _DesignCanvasToolbar({
    required this.device,
    required this.zoom,
    required this.showSafeArea,
    required this.showGuides,
    required this.showRulers,
    required this.snapToGuides,
    required this.showHandles,
    required this.onDeviceChanged,
    required this.onZoomChanged,
    required this.onToggleSafeArea,
    required this.onToggleGuides,
    required this.onToggleRulers,
    required this.onToggleSnapping,
    required this.onToggleHandles,
  });

  final CanvasDeviceProfile device;
  final double zoom;
  final bool showSafeArea;
  final bool showGuides;
  final bool showRulers;
  final bool snapToGuides;
  final bool showHandles;
  final ValueChanged<CanvasDeviceProfile> onDeviceChanged;
  final ValueChanged<double> onZoomChanged;
  final ValueChanged<bool> onToggleSafeArea;
  final ValueChanged<bool> onToggleGuides;
  final ValueChanged<bool> onToggleRulers;
  final ValueChanged<bool> onToggleSnapping;
  final ValueChanged<bool> onToggleHandles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DropdownButton<CanvasDeviceProfile>(
                value: device,
                items: CanvasDeviceProfiles.all
                    .map(
                      (profile) => DropdownMenuItem<CanvasDeviceProfile>(
                        value: profile,
                        child: Text(profile.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (profile) {
                  if (profile != null) {
                    onDeviceChanged(profile);
                  }
                },
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.zoom_out),
                    Expanded(
                      child: Slider(
                        value: zoom.clamp(_kMinCanvasZoom, _kMaxCanvasZoom),
                        min: _kMinCanvasZoom,
                        max: _kMaxCanvasZoom,
                        onChanged: onZoomChanged,
                      ),
                    ),
                    Text('${(zoom * 100).round()}%'),
                    const Icon(Icons.zoom_in),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('Safe area'),
                selected: showSafeArea,
                onSelected: onToggleSafeArea,
              ),
              FilterChip(
                label: const Text('Guides'),
                selected: showGuides,
                onSelected: onToggleGuides,
              ),
              FilterChip(
                label: const Text('Rulers'),
                selected: showRulers,
                onSelected: onToggleRulers,
              ),
              FilterChip(
                label: const Text('Snapping'),
                selected: snapToGuides,
                onSelected: onToggleSnapping,
              ),
              FilterChip(
                label: const Text('Handles'),
                selected: showHandles,
                onSelected: onToggleHandles,
              ),
              FilterChip(
                label: const Text('Sample data'),
                selected: true,
                onSelected: (_) {},
                side: BorderSide(color: theme.colorScheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Autoscroll + inline spacing previews coming in 6.1.2 — drag near edges for upcoming autoscroll behavior.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _DesignCanvasViewport extends StatelessWidget {
  const _DesignCanvasViewport({
    required this.documentState,
    required this.selection,
    required this.device,
    required this.showSafeArea,
    required this.showGuides,
    required this.showRulers,
    required this.snapToGuides,
    required this.showHandles,
    required this.zoom,
    required this.controller,
    required this.onZoomInteraction,
    required this.deviceKey,
    required this.dropPreview,
    required this.onDragHover,
    required this.onDragLeave,
    required this.onDrop,
    required this.onKeyboardCommand,
    required this.transformService,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final CanvasDeviceProfile device;
  final bool showSafeArea;
  final bool showGuides;
  final bool showRulers;
  final bool snapToGuides;
  final bool showHandles;
  final double zoom;
  final TransformationController controller;
  final ValueChanged<double> onZoomInteraction;
  final GlobalKey deviceKey;
  final _DropPreview? dropPreview;
  final void Function(
    ToolboxDragPayload? payload,
    Offset? localPosition,
    Size? surfaceSize,
  ) onDragHover;
  final VoidCallback onDragLeave;
  final Future<void> Function(
    ToolboxDragPayload payload,
    Offset localPosition,
    Size surfaceSize,
  ) onDrop;
  final ValueChanged<String> onKeyboardCommand;
  final CanvasTransformService transformService;

  @override
  Widget build(BuildContext context) {
    const rulerThickness = 28.0;
    final offset = showRulers ? rulerThickness : 0.0;
    final background = Theme.of(context).colorScheme.surfaceVariant;
    return LayoutBuilder(
      builder: (context, constraints) {
        return DecoratedBox(
          decoration: BoxDecoration(color: background.withOpacity(0.3)),
          child: DragTarget<ToolboxDragPayload>(
            onMove: (details) {
              final renderBox =
                  deviceKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox == null) {
                onDragHover(null, null, null);
                return;
              }
              final local = renderBox.globalToLocal(details.offset);
              onDragHover(details.data, local, renderBox.size);
            },
            onLeave: (_) => onDragLeave(),
            onAcceptWithDetails: (details) async {
              final renderBox =
                  deviceKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox == null) {
                return;
              }
              final local = renderBox.globalToLocal(details.offset);
              await onDrop(details.data, local, renderBox.size);
            },
            builder: (context, candidateData, rejectedData) {
              return Stack(
                children: [
                  if (showRulers)
                    Positioned(
                      left: offset,
                      right: 0,
                      height: rulerThickness,
                      child: CustomPaint(
                        painter: _CanvasRulerPainter(
                          axis: Axis.horizontal,
                          zoom: zoom,
                        ),
                      ),
                    ),
                  if (showRulers)
                    Positioned(
                      top: offset,
                      bottom: 0,
                      width: rulerThickness,
                      child: CustomPaint(
                        painter: _CanvasRulerPainter(
                          axis: Axis.vertical,
                          zoom: zoom,
                        ),
                      ),
                    ),
                  Positioned.fill(
                    left: offset,
                    top: offset,
                    child: ClipRect(
                      child: Semantics(
                        label: 'Design canvas',
                        hint:
                            'Use mouse, touch, or keyboard shortcuts to manipulate the selected widget.',
                        child: InteractiveViewer(
                          transformationController: controller,
                          minScale: _kMinCanvasZoom,
                          maxScale: _kMaxCanvasZoom,
                          constrained: false,
                          boundaryMargin: const EdgeInsets.all(800),
                          onInteractionUpdate: (_) => onZoomInteraction(
                            controller.value.getMaxScaleOnAxis(),
                          ),
                          child: Center(
                            child: _DeviceSurface(
                              key: deviceKey,
                              documentState: documentState,
                              selection: selection,
                              device: device,
                              showSafeArea: showSafeArea,
                              showGuides: showGuides,
                              snapToGuides: snapToGuides,
                              showHandles: showHandles,
                              dropPreview: dropPreview,
                              onContextAction: onKeyboardCommand,
                              transformService: transformService,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _DeviceSurface extends StatelessWidget {
  const _DeviceSurface({
    super.key,
    required this.documentState,
    required this.selection,
    required this.device,
    required this.showSafeArea,
    required this.showGuides,
    required this.snapToGuides,
    required this.showHandles,
    required this.dropPreview,
    required this.onContextAction,
    required this.transformService,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final CanvasDeviceProfile device;
  final bool showSafeArea;
  final bool showGuides;
  final bool snapToGuides;
  final bool showHandles;
  final _DropPreview? dropPreview;
  final ValueChanged<String> onContextAction;
  final CanvasTransformService transformService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outline = documentState.outline;
    final selectionLabel = selection.primaryId == null
        ? 'Nothing selected'
        : 'Selected: ${selection.primaryId}';
    final overlayMetrics = showHandles
        ? _computeOverlayMetrics(
            device.logicalSize,
            selection,
            documentState,
          )
        : const <_OverlayNodeMetrics>[];

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTapDown: (details) =>
              _showContextMenu(context, details.globalPosition),
          child: Container(
            width: device.logicalSize.width,
            height: device.logicalSize.height,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(
                  device.kind == DeviceKind.desktop ? 12 : 28),
              border: Border.all(color: theme.colorScheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                  device.kind == DeviceKind.desktop ? 12 : 28),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DesignSurfacePainter(
                        color: theme.colorScheme.primary.withOpacity(0.08),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            label: selectionLabel,
                            hint:
                                'Current selection summary. Use Tab to focus handles.',
                            child: Text(
                              selectionLabel,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: outline.isEmpty
                                ? const Center(
                                    child:
                                        Text('Load XAML to populate preview.'),
                                  )
                                : ListView.builder(
                                    itemCount: outline.length.clamp(0, 5),
                                    itemBuilder: (context, index) {
                                      final summary = outline[index];
                                      return Card(
                                        color: theme.colorScheme.surfaceVariant
                                            .withOpacity(0.6),
                                        child: ListTile(
                                          dense: true,
                                          leading: const Icon(
                                              Icons.widgets_outlined),
                                          title: Text(summary.displayName),
                                          subtitle: Text(
                                            'Depth ${summary.depth} · id ${summary.id}',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showGuides)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _GuideOverlayPainter(
                            color: theme.colorScheme.primary.withOpacity(0.4),
                          ),
                        ),
                      ),
                    ),
                  if (showSafeArea)
                    Positioned(
                      left: device.safeArea.left,
                      top: device.safeArea.top,
                      right: device.safeArea.right,
                      bottom: device.safeArea.bottom,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.8),
                            width: 1.8,
                          ),
                          color: Colors.orange.withOpacity(0.08),
                        ),
                      ),
                    ),
                  if (showHandles)
                    ...overlayMetrics.map(
                      (metrics) => _OverlayBoundingBox(
                        metrics: metrics,
                        onTransform: (command) =>
                            _applyOverlayTransform(metrics, command),
                      ),
                    ),
                  if (showHandles)
                    Positioned(
                      left: 24,
                      top: 24,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Tip: Arrow keys nudge • Shift+Arrow = 10px • ⌘/Ctrl+D duplicates',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (snapToGuides)
          Positioned(
            top: 16,
            right: 16,
            child: Chip(
              label: const Text('Snapping on'),
              avatar: const Icon(Icons.push_pin),
              backgroundColor: theme.colorScheme.primaryContainer,
            ),
          ),
        if (dropPreview != null &&
            dropPreview!.intent.operation != DropIntentOperation.addChild)
          Positioned(
            left: 0,
            right: 0,
            top: dropPreview!.intent.indicatorY -
                (dropPreview!.intent.operation == DropIntentOperation.addChild
                    ? 0
                    : 1),
            child: Container(
              height: 3,
              color: dropPreview!.intent.isValid
                  ? Colors.greenAccent
                  : Colors.redAccent,
            ),
          ),
        if (dropPreview != null &&
            dropPreview!.intent.operation == DropIntentOperation.addChild)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: dropPreview!.intent.isValid
                        ? Colors.greenAccent
                        : Colors.redAccent,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        if (dropPreview != null)
          Positioned(
            left: 24,
            bottom: 24,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.65),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                dropPreview!.message,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  List<_OverlayNodeMetrics> _computeOverlayMetrics(
    Size surfaceSize,
    SelectionState selection,
    DocumentState documentState,
  ) {
    final selectedSummaries = selection.nodeIds
        .map(documentState.summaryById)
        .whereType<DocumentNodeSummary>()
        .toList();
    final fallback = documentState.outline.isEmpty
        ? <DocumentNodeSummary>[]
        : <DocumentNodeSummary>[documentState.outline.first];
    final nodes = selectedSummaries.isEmpty ? fallback : selectedSummaries;
    final width = surfaceSize.width - 96;
    const double baseTop = 120;
    const double boxHeight = 110;
    const double gap = 24;
    return [
      for (var i = 0; i < nodes.length; i++)
        _OverlayNodeMetrics(
          nodeId: nodes[i].id,
          rect: Rect.fromLTWH(
            48 + i * 8,
            baseTop + i * (boxHeight + gap),
            math.max(140, width - i * 16),
            boxHeight,
          ),
          label: nodes[i].displayName,
          isPrimary: nodes[i].id == selection.primaryId,
        ),
    ];
  }

  Future<void> _showContextMenu(BuildContext context, Offset position) async {
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
          position.dx, position.dy, position.dx, position.dy),
      items: const [
        PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        PopupMenuItem(value: 'group', child: Text('Group Selection')),
        PopupMenuItem(value: 'align', child: Text('Align Middle')),
      ],
    );
    if (selected == null) {
      return;
    }
    switch (selected) {
      case 'duplicate':
        onContextAction('Duplicate command triggered from context menu.');
        break;
      case 'group':
        onContextAction('Group selection command triggered.');
        break;
      case 'align':
        _applySelectionTransform(
          CanvasTransformCommand(
            type: CanvasTransformType.move,
            targetId: '',
            offset: const Offset(0, -20),
          ),
        );
        break;
    }
  }

  void _applySelectionTransform(CanvasTransformCommand command) {
    final targetId = selection.primaryId ??
        (selection.nodeIds.isNotEmpty ? selection.nodeIds.first : null);
    if (targetId == null) {
      onContextAction('Select a node to transform first.');
      return;
    }
    transformService.applyTransform(command.copyWith(targetId: targetId));
    final latest = transformService.history.isEmpty
        ? 'Applied transform.'
        : transformService.history.last;
    onContextAction(latest);
  }

  void _applyOverlayTransform(
    _OverlayNodeMetrics metrics,
    CanvasTransformCommand command,
  ) {
    transformService.applyTransform(
      command.copyWith(targetId: metrics.nodeId),
    );
    final latest = transformService.history.isEmpty
        ? 'Applied transform.'
        : transformService.history.last;
    onContextAction(latest);
  }
}

class _OverlayNodeMetrics {
  const _OverlayNodeMetrics({
    required this.nodeId,
    required this.rect,
    required this.label,
    required this.isPrimary,
  });

  final String nodeId;
  final Rect rect;
  final String label;
  final bool isPrimary;
}

class _OverlayBoundingBox extends StatelessWidget {
  const _OverlayBoundingBox({
    required this.metrics,
    required this.onTransform,
  });

  final _OverlayNodeMetrics metrics;
  final void Function(CanvasTransformCommand command) onTransform;

  @override
  Widget build(BuildContext context) {
    final rect = metrics.rect;
    final color = metrics.isPrimary ? Colors.blueAccent : Colors.white;
    final handleColor = metrics.isPrimary ? Colors.blueAccent : Colors.white70;
    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Semantics(
        label: '${metrics.label} overlay',
        hint:
            'Drag to reposition. Use keyboard shortcuts for precision. Handles support screen reader actions.',
        child: GestureDetector(
          onPanUpdate: (details) => onTransform(
            CanvasTransformCommand(
              type: CanvasTransformType.move,
              targetId: '',
              offset: details.delta,
            ),
          ),
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: color,
                    width: 1.5,
                  ),
                ),
              ),
              Positioned(
                top: -24,
                left: rect.width / 2 - 12,
                child: Semantics(
                  button: true,
                  label: '${metrics.label} rotation handle',
                  hint: 'Drag to rotate or double tap to rotate 5 degrees.',
                  onTap: () => onTransform(
                    CanvasTransformCommand(
                      type: CanvasTransformType.rotate,
                      targetId: '',
                      rotationDeltaDegrees: 5,
                    ),
                  ),
                  child: GestureDetector(
                    onPanUpdate: (details) => onTransform(
                      CanvasTransformCommand(
                        type: CanvasTransformType.rotate,
                        targetId: '',
                        rotationDeltaDegrees: details.delta.dx,
                      ),
                    ),
                    child:
                        Icon(Icons.rotate_right, color: handleColor, size: 24),
                  ),
                ),
              ),
              ..._handleAnchors.map(
                (anchor) => Positioned(
                  left: anchor.position.dx * rect.width - 6,
                  top: anchor.position.dy * rect.height - 6,
                  child: Semantics(
                    button: true,
                    label:
                        '${metrics.label} ${anchor.semanticLabel} resize handle',
                    hint: 'Drag to resize. Double tap to adjust 2 pixels.',
                    onTap: () => onTransform(
                      CanvasTransformCommand(
                        type: CanvasTransformType.resize,
                        targetId: '',
                        sizeDelta: Size(
                          anchor.direction.dx * 2,
                          anchor.direction.dy * 2,
                        ),
                      ),
                    ),
                    child: GestureDetector(
                      onPanUpdate: (details) => onTransform(
                        CanvasTransformCommand(
                          type: CanvasTransformType.resize,
                          targetId: '',
                          sizeDelta: Size(
                            details.delta.dx * anchor.direction.dx,
                            details.delta.dy * anchor.direction.dy,
                          ),
                        ),
                      ),
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: handleColor,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: rect.height / 2 - 8,
                left: -20,
                child:
                    Icon(Icons.push_pin_outlined, color: handleColor, size: 16),
              ),
              Positioned(
                top: rect.height / 2 - 8,
                right: -20,
                child:
                    Icon(Icons.push_pin_outlined, color: handleColor, size: 16),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    metrics.label,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const List<_HandleAnchor> _handleAnchors = <_HandleAnchor>[
    _HandleAnchor(
      position: Offset(0, 0),
      direction: Offset(-1, -1),
      semanticLabel: 'top left',
    ),
    _HandleAnchor(
      position: Offset(0.5, 0),
      direction: Offset(0, -1),
      semanticLabel: 'top edge',
    ),
    _HandleAnchor(
      position: Offset(1, 0),
      direction: Offset(1, -1),
      semanticLabel: 'top right',
    ),
    _HandleAnchor(
      position: Offset(0, 0.5),
      direction: Offset(-1, 0),
      semanticLabel: 'left edge',
    ),
    _HandleAnchor(
      position: Offset(1, 0.5),
      direction: Offset(1, 0),
      semanticLabel: 'right edge',
    ),
    _HandleAnchor(
      position: Offset(0, 1),
      direction: Offset(-1, 1),
      semanticLabel: 'bottom left',
    ),
    _HandleAnchor(
      position: Offset(0.5, 1),
      direction: Offset(0, 1),
      semanticLabel: 'bottom edge',
    ),
    _HandleAnchor(
      position: Offset(1, 1),
      direction: Offset(1, 1),
      semanticLabel: 'bottom right',
    ),
  ];
}

class _HandleAnchor {
  const _HandleAnchor({
    required this.position,
    required this.direction,
    required this.semanticLabel,
  });

  final Offset position;
  final Offset direction;
  final String semanticLabel;
}

class _PreviewPane extends ConsumerStatefulWidget {
  const _PreviewPane({
    required this.documentState,
    required this.selection,
    required this.device,
    required this.bindingInspectorBuilder,
    required this.transformService,
  });

  final DocumentState documentState;
  final SelectionState selection;
  final CanvasDeviceProfile device;
  final Widget Function() bindingInspectorBuilder;
  final CanvasTransformService transformService;

  @override
  ConsumerState<_PreviewPane> createState() => _PreviewPaneState();
}

class _PreviewPaneState extends ConsumerState<_PreviewPane> {
  bool _isHotReloading = false;
  DateTime? _lastReload;
  bool _runtimeMode = true;

  Future<void> _triggerHotReload() async {
    if (_isHotReloading) {
      return;
    }
    final synchronizer = ref.read(runtimeStateSynchronizerProvider.notifier);
    synchronizer.startSync();
    setState(() => _isHotReloading = true);
    await Future<void>.delayed(const Duration(seconds: 1));
    final selected = widget.selection.primaryId;
    if (selected == null) {
      synchronizer.failSync('Select a node to mirror runtime state.');
    } else {
      synchronizer.completeSync({
        'SelectionId': selected,
        'Device': widget.device.displayName,
        'Mode': _runtimeMode ? 'Runtime' : 'Design',
        'Timestamp': DateTime.now().toIso8601String(),
      });
    }
    setState(() {
      _isHotReloading = false;
      _lastReload = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outline = widget.documentState.outline;
    final runtimeState = ref.watch(runtimeStateSynchronizerProvider);
    final history = widget.transformService.history.reversed.toList();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Design snapshot'),
                    icon: Icon(Icons.design_services),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Runtime preview'),
                    icon: Icon(Icons.play_arrow),
                  ),
                ],
                selected: <bool>{_runtimeMode},
                onSelectionChanged: (values) {
                  setState(() {
                    _runtimeMode = values.first;
                  });
                  if (!values.first) {
                    ref
                        .read(runtimeStateSynchronizerProvider.notifier)
                        .mirrorRuntimeToDesign();
                  }
                },
              ),
              const SizedBox(width: 16),
              FilledButton.tonalIcon(
                onPressed: _isHotReloading ? null : _triggerHotReload,
                icon: _isHotReloading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bolt),
                label: const Text('Hot reload'),
              ),
              const SizedBox(width: 16),
              Text('Device: ${widget.device.displayName}'),
              const SizedBox(width: 16),
              FilledButton.tonalIcon(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (context) => widget.bindingInspectorBuilder(),
                  );
                },
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Binding inspector'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _isHotReloading
                ? 'Compiling generated Dart from XAML…'
                : _lastReload == null
                    ? 'Preview not built yet.'
                    : 'Last hot reload at ${TimeOfDay.fromDateTime(_lastReload!).format(context)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Chip(
                avatar: Icon(
                  runtimeState.isSyncing
                      ? Icons.sync
                      : runtimeState.lastError != null
                          ? Icons.error_outline
                          : Icons.data_saver_on,
                ),
                label: Text(
                  runtimeState.isSyncing
                      ? 'Runtime sync in progress'
                      : runtimeState.lastError != null
                          ? runtimeState.lastError!
                          : runtimeState.hasRuntimeState
                              ? 'Runtime state mirrored to design'
                              : 'No runtime updates yet',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Align(
              alignment: Alignment.center,
              child: AspectRatio(
                aspectRatio: widget.device.logicalSize.width /
                    widget.device.logicalSize.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: theme.colorScheme.surface,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: _runtimeMode
                        ? _RuntimePreviewContent(outline: outline)
                        : _DesignSnapshotContent(outline: outline),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Transform history',
                style: theme.textTheme.titleMedium,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: history.isEmpty
                    ? null
                    : () {
                        setState(widget.transformService.reset);
                      },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear'),
              ),
            ],
          ),
          SizedBox(
            height: 120,
            child: history.isEmpty
                ? const Center(child: Text('No transforms yet.'))
                : ListView.builder(
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      final entry = history[index];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.history),
                        title: Text(entry),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _RuntimePreviewContent extends StatelessWidget {
  const _RuntimePreviewContent({required this.outline});

  final List<DocumentNodeSummary> outline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (outline.isEmpty) {
      return const Center(
        child: Text('No nodes to render — author some XAML first.'),
      );
    }
    return ListView.builder(
      itemCount: outline.length,
      itemBuilder: (context, index) {
        final summary = outline[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.preview),
            title: Text(summary.displayName),
            subtitle: Text('Node id ${summary.id}'),
            trailing: IconButton(
              icon: const Icon(Icons.visibility),
              onPressed: () {},
            ),
          ),
        );
      },
    );
  }
}

class _DesignSnapshotContent extends StatelessWidget {
  const _DesignSnapshotContent({required this.outline});

  final List<DocumentNodeSummary> outline;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.layers, size: 48),
          const SizedBox(height: 8),
          Text(
            outline.isEmpty
                ? 'No design snapshot available.'
                : 'Snapshot contains ${outline.length} nodes.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Switch to runtime preview to simulate reactive bindings.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _DropInsertionHint {
  const _DropInsertionHint({required this.parentId, this.index});

  final String parentId;
  final int? index;
}

class _DropPreview {
  const _DropPreview({
    required this.intent,
    required this.payloadName,
    required this.message,
    required this.targetName,
  });

  final DropIntentResult intent;
  final String payloadName;
  final String message;
  final String targetName;
}

class _DesignSurfacePainter extends CustomPainter {
  const _DesignSurfacePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const spacing = 32.0;
    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DesignSurfacePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _GuideOverlayPainter extends CustomPainter {
  const _GuideOverlayPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final guidePaint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(center.dx, 0),
      Offset(center.dx, size.height),
      guidePaint,
    );
    canvas.drawLine(
      Offset(0, center.dy),
      Offset(size.width, center.dy),
      guidePaint,
    );
    final margin = 32.0;
    final rect = Rect.fromLTWH(
      margin,
      margin,
      size.width - margin * 2,
      size.height - margin * 2,
    );
    final rectPaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRect(rect, rectPaint);
  }

  @override
  bool shouldRepaint(covariant _GuideOverlayPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _CanvasRulerPainter extends CustomPainter {
  _CanvasRulerPainter({
    required this.axis,
    required this.zoom,
  });

  final Axis axis;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = Colors.black.withOpacity(0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & size, background);

    final paint = Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..strokeWidth = 1;
    final step = (50 * zoom).clamp(10, 120);
    final length = axis == Axis.horizontal ? size.width : size.height;
    if (length <= 0) {
      return;
    }
    for (double offset = 0; offset <= length; offset += step) {
      final isMajor = ((offset / step).round() % 2) == 0;
      final tick = isMajor ? 12.0 : 6.0;
      if (axis == Axis.horizontal) {
        canvas.drawLine(
          Offset(offset, size.height),
          Offset(offset, size.height - tick),
          paint,
        );
      } else {
        canvas.drawLine(
          Offset(size.width, offset),
          Offset(size.width - tick, offset),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasRulerPainter oldDelegate) {
    return oldDelegate.axis != axis || oldDelegate.zoom != zoom;
  }
}

class _PaneCard extends StatelessWidget {
  const _PaneCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

double _resolveSplitHeight({
  required double totalExtent,
  required double ratio,
  double minExtent = _kMinSplitExtent,
}) {
  if (!totalExtent.isFinite || totalExtent <= 0) {
    return 0;
  }
  final effectiveMin = math.min(minExtent, totalExtent / 2);
  final maxExtent = totalExtent - effectiveMin;
  if (maxExtent <= effectiveMin) {
    return totalExtent / 2;
  }
  final desired = ratio * totalExtent;
  return _clampExtent(desired, effectiveMin, maxExtent);
}

double _effectiveMinExtent(double totalExtent) {
  if (!totalExtent.isFinite || totalExtent <= 0) {
    return 0;
  }
  return math.min(_kMinSplitExtent, totalExtent / 2);
}

double _clampExtent(double value, double min, double max) {
  if (max <= min) {
    return min;
  }
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}

const _sampleDocument = '''
<Column xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <TextBlock x:Name="TitleLabel" Text="Hello Editor" />
  <StackPanel x:Name="ButtonRow" Orientation="Horizontal" Spacing="12">
    <Button Content="Primary" />
    <Button Content="Secondary" />
  </StackPanel>
</Column>
''';
