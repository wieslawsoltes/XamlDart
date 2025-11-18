import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';

import '../document/document_tree.dart';
import 'document_service.dart';

@immutable
class SelectionState {
  const SelectionState({
    this.primaryId,
    this.nodeIds = const [],
    this.breadcrumbs = const [],
    this.focusIndex = -1,
    this.isMultiSelect = false,
  });

  final String? primaryId;
  final List<String> nodeIds;
  final List<DocumentNodeSummary> breadcrumbs;
  final int focusIndex;
  final bool isMultiSelect;

  bool get hasSelection => primaryId != null;
  String? get focusedId => (focusIndex >= 0 && focusIndex < nodeIds.length)
      ? nodeIds[focusIndex]
      : null;
}

class SelectionService extends StateNotifier<SelectionState> {
  SelectionService(this._ref) : super(const SelectionState());

  final Ref _ref;
  final _listeners = <void Function(SelectionState)>[];
  final _history = <SelectionState>[];
  static const _historyLimit = 10;

  void addSelectionListener(void Function(SelectionState) listener) {
    _listeners.add(listener);
  }

  void removeSelectionListener(void Function(SelectionState) listener) {
    _listeners.remove(listener);
  }

  List<SelectionState> get recentSelections => List.unmodifiable(_history);

  void _emit(SelectionState next) {
    for (final listener in List.of(_listeners)) {
      listener(next);
    }
  }

  void _recordHistory(SelectionState state) {
    _history.add(state);
    if (_history.length > _historyLimit) {
      _history.removeAt(0);
    }
  }

  void selectNode(
    String nodeId, {
    bool additive = false,
    bool rangeSelect = false,
  }) {
    final documentState = _ref.read(documentServiceProvider);
    final summary = documentState.summaryById(nodeId);
    if (summary == null) {
      return;
    }
    final currentIds = List<String>.from(state.nodeIds);
    List<String> nextSelection;
    if (rangeSelect && currentIds.isNotEmpty && state.focusIndex != -1) {
      nextSelection = _rangeSelect(currentIds[state.focusIndex], nodeId);
    } else if (additive) {
      if (currentIds.contains(nodeId)) {
        nextSelection = currentIds;
      } else {
        currentIds.add(nodeId);
        nextSelection = currentIds;
      }
    } else {
      nextSelection = [nodeId];
    }
    final focusIndex = nextSelection.indexOf(nodeId);
    final nextState = SelectionState(
      primaryId: nodeId,
      nodeIds: nextSelection,
      breadcrumbs: documentState.breadcrumbsFor(nodeId),
      focusIndex: focusIndex,
      isMultiSelect: nextSelection.length > 1,
    );
    state = nextState;
    _recordHistory(nextState);
    _emit(nextState);
  }

  void extendSelection(String nodeId) => selectNode(
        nodeId,
        additive: true,
      );

  void rangeSelectTo(String nodeId) => selectNode(
        nodeId,
        rangeSelect: true,
      );

  void selectParent() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final document = _ref.read(documentServiceProvider);
    final parentId = document.snapshot?.ast.parentIdOf(currentId);
    if (parentId != null) {
      selectNode(parentId);
    }
  }

  void selectFirstChild() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final firstChild = _firstChildElementId(currentId);
    if (firstChild != null) {
      selectNode(firstChild);
    }
  }

  void selectPreviousSibling() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final previous = _siblingElementId(currentId, forward: false);
    if (previous != null) {
      selectNode(previous);
    }
  }

  void selectNextSibling() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final next = _siblingElementId(currentId, forward: true);
    if (next != null) {
      selectNode(next);
    }
  }

  void selectFirstSibling() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final ast = _ref.read(documentServiceProvider).snapshot?.ast;
    final parentId = ast?.parentIdOf(currentId);
    if (parentId == null) {
      return;
    }
    final siblings = ast?.childIdsOf(parentId);
    if (siblings != null && siblings.isNotEmpty) {
      selectNode(siblings.first);
    }
  }

  void selectLastSibling() {
    final currentId = state.primaryId;
    if (currentId == null) {
      return;
    }
    final ast = _ref.read(documentServiceProvider).snapshot?.ast;
    final parentId = ast?.parentIdOf(currentId);
    if (parentId == null) {
      return;
    }
    final siblings = ast?.childIdsOf(parentId);
    if (siblings != null && siblings.isNotEmpty) {
      selectNode(siblings.last);
    }
  }

  void clear() {
    state = const SelectionState();
    _recordHistory(state);
    _emit(state);
  }

  List<String> _rangeSelect(String anchorId, String targetId) {
    final ast = _ref.read(documentServiceProvider).snapshot?.ast;
    if (ast == null) {
      return [targetId];
    }
    final outline = ast.outline.map((summary) => summary.id).toList();
    final anchorIndex = outline.indexOf(anchorId);
    final targetIndex = outline.indexOf(targetId);
    if (anchorIndex == -1 || targetIndex == -1) {
      return [targetId];
    }
    final start = anchorIndex < targetIndex ? anchorIndex : targetIndex;
    final end = anchorIndex > targetIndex ? anchorIndex : targetIndex;
    return outline.sublist(start, end + 1);
  }

  String? _firstChildElementId(String parentId) {
    final document = _ref.read(documentServiceProvider);
    final childIds = document.snapshot?.ast.childIdsOf(parentId);
    if (childIds == null) {
      return null;
    }
    for (final id in childIds) {
      final summary = document.summaryById(id);
      if (summary != null && summary.kind == DocumentNodeKind.element) {
        return id;
      }
    }
    return null;
  }

  String? _siblingElementId(String nodeId, {required bool forward}) {
    final document = _ref.read(documentServiceProvider);
    final ast = document.snapshot?.ast;
    if (ast == null) {
      return null;
    }
    String? current = nodeId;
    while (true) {
      current = forward
          ? ast.nextSiblingOf(current!)
          : ast.previousSiblingOf(current!);
      if (current == null) {
        return null;
      }
      final summary = document.summaryById(current);
      if (summary != null && summary.kind == DocumentNodeKind.element) {
        return current;
      }
    }
  }
}

final selectionServiceProvider =
    StateNotifierProvider<SelectionService, SelectionState>(
  (ref) => SelectionService(ref),
);
