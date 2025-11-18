import 'dart:async';

import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';

import '../document/document_diff.dart';
import '../document/document_edit.dart';
import '../document/document_patch.dart';
import '../document/document_snapshot.dart';
import '../document/document_tree.dart';

@immutable
class DocumentState {
  const DocumentState({this.snapshot});

  final DocumentSnapshot? snapshot;

  bool get hasDocument => snapshot != null;

  List<DocumentNodeSummary> get outline =>
      snapshot?.outline ?? const <DocumentNodeSummary>[];

  DocumentNodeSummary? summaryById(String id) => snapshot?.summaryById(id);

  List<DocumentNodeSummary> breadcrumbsFor(String id) =>
      snapshot?.breadcrumbsFor(id) ?? const <DocumentNodeSummary>[];

  NodeInspection? inspect(String id) => snapshot?.inspect(id);
}

@immutable
class IncrementalDocumentUpdate {
  IncrementalDocumentUpdate({
    required this.snapshot,
    required this.edit,
    required this.patch,
    required Set<String> touchedNodeIds,
    required Set<String> removedNodeIds,
    required Set<String> affectedNodeIds,
    required this.anchorNodeId,
  })  : touchedNodeIds = Set.unmodifiable(touchedNodeIds),
        removedNodeIds = Set.unmodifiable(removedNodeIds),
        affectedNodeIds = Set.unmodifiable(affectedNodeIds);

  final DocumentSnapshot snapshot;
  final DocumentTextEdit edit;
  final DocumentPatch patch;
  final Set<String> touchedNodeIds;
  final Set<String> removedNodeIds;
  final Set<String> affectedNodeIds;
  final String? anchorNodeId;

  DocumentDiff get diff => patch.diff;
}

class DocumentService extends StateNotifier<DocumentState> {
  DocumentService()
      : _parser = dart2xaml.XamlParser(),
        _astBuilder = DocumentAstBuilder(),
        super(const DocumentState());

  final dart2xaml.XamlParser _parser;
  final DocumentAstBuilder _astBuilder;
  final _changesController =
      StreamController<IncrementalDocumentUpdate>.broadcast();

  DocumentSnapshot? get snapshot => state.snapshot;
  Stream<IncrementalDocumentUpdate> get changes => _changesController.stream;

  Future<DocumentSnapshot> loadFromText(String xaml, {Uri? uri}) async {
    final parsed = _parser.parse(xaml, uri: uri);
    final ast = _astBuilder.build(parsed);
    final snapshot = DocumentSnapshot(
      document: parsed,
      source: xaml,
      ast: ast,
    );
    state = DocumentState(snapshot: snapshot);
    return snapshot;
  }

  Future<IncrementalDocumentUpdate> applyTextEdit(
    DocumentTextEdit edit, {
    Uri? uri,
  }) async {
    final previous = state.snapshot;
    if (previous == null) {
      throw StateError('Cannot apply an edit without a loaded document.');
    }
    final nextSource = edit.apply(previous.source);
    final parsed = _parser.parse(nextSource, uri: uri);
    final ast = _astBuilder.build(parsed);
    final snapshot = DocumentSnapshot(
      document: parsed,
      source: nextSource,
      ast: ast,
    );

    final touched = ast.nodesIntersectingRange(edit.insertedRange);
    final removed = previous.ast.nodesIntersectingRange(edit.deletedRange);
    final affected = <String>{
      ...touched,
      ...removed,
    };

    void addAncestors(DocumentAst currentAst, Iterable<String> ids) {
      for (final id in ids) {
        affected.addAll(currentAst.ancestorChain(id));
      }
    }

    addAncestors(ast, touched);
    addAncestors(previous.ast, removed);

    var anchorNodeId = touched.isNotEmpty
        ? touched.first
        : (removed.isNotEmpty ? removed.first : null);
    anchorNodeId ??= ast.nearestNodeToOffset(edit.start) ??
        previous.ast.nearestNodeToOffset(edit.start);
    if (anchorNodeId != null) {
      final existsInNewAst = ast.nodeById(anchorNodeId) != null;
      final anchorAst = existsInNewAst ? ast : previous.ast;
      affected.add(anchorNodeId);
      affected.addAll(anchorAst.ancestorChain(anchorNodeId));
    }

    final deletedText = previous.source.substring(edit.start, edit.end);
    final reverseEdit = DocumentTextEdit(
      start: edit.start,
      end: edit.start + edit.replacement.length,
      replacement: deletedText,
    );
    final diff = diffDocumentSnapshots(
      previous,
      snapshot,
      scopedNodeIds: affected,
    );
    final patch = DocumentPatch(
      before: previous,
      after: snapshot,
      forwardEdit: edit,
      reverseEdit: reverseEdit,
      diff: diff,
    );

    final update = IncrementalDocumentUpdate(
      snapshot: snapshot,
      edit: edit,
      patch: patch,
      touchedNodeIds: touched,
      removedNodeIds: removed,
      affectedNodeIds: affected,
      anchorNodeId: anchorNodeId,
    );
    state = DocumentState(snapshot: snapshot);
    _emitChange(update);
    return update;
  }

  void _emitChange(IncrementalDocumentUpdate update) {
    if (!_changesController.isClosed) {
      _changesController.add(update);
    }
  }

  @override
  void dispose() {
    _changesController.close();
    super.dispose();
  }
}

final documentServiceProvider =
    StateNotifierProvider<DocumentService, DocumentState>(
  (ref) => DocumentService(),
);

final documentSnapshotProvider = Provider<DocumentSnapshot?>(
  (ref) => ref.watch(documentServiceProvider).snapshot,
);

final documentOutlineProvider = Provider<List<DocumentNodeSummary>>(
  (ref) => ref.watch(documentServiceProvider).outline,
);

final documentChangesProvider = Provider<Stream<IncrementalDocumentUpdate>>(
  (ref) => ref.watch(documentServiceProvider.notifier).changes,
);
