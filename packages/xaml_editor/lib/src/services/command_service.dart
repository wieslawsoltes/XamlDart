import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:riverpod/riverpod.dart';

import '../commands/document_commands.dart';
import '../document/document_edit.dart';
import '../document/document_patch.dart';
import '../document/document_snapshot.dart';
import '../document/text_diff.dart';
import '../document/xaml_serializer.dart';
import 'document_service.dart';

class CommandService {
  CommandService(this._ref);

  final Ref _ref;
  final List<DocumentPatch> _undoStack = [];
  final List<DocumentPatch> _redoStack = [];
  final XamlSerializer _serializer = const XamlSerializer(
    preserveWhitespace: true,
  );

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  List<DocumentPatch> get undoStack => List.unmodifiable(_undoStack);
  List<DocumentPatch> get redoStack => List.unmodifiable(_redoStack);

  Future<IncrementalDocumentUpdate> run(EditorCommand command) async {
    final documentService = _ref.read(documentServiceProvider.notifier);
    final snapshot = documentService.snapshot;
    if (snapshot == null) {
      throw StateError('No document loaded.');
    }
    final context = DocumentCommandContext(snapshot: snapshot);
    final nextDocument = await command.execute(context);
    final annotationProvider = (dart2xaml.ElementNode node) {
      final nodeId = snapshot.nodeIdForNode(node);
      if (nodeId == null) {
        return null;
      }
      return {'x:EditorNodeId': nodeId};
    };
    final replacement = _serializer.serializeDocument(
      nextDocument,
      annotationProvider: annotationProvider,
    );
    final edit = computeTextEdit(snapshot.source, replacement);
    final update = await documentService.applyTextEdit(edit);
    _undoStack.add(update.patch);
    _redoStack.clear();
    return update;
  }

  Future<IncrementalDocumentUpdate> undo() async {
    final documentService = _ref.read(documentServiceProvider.notifier);
    if (_undoStack.isEmpty) {
      throw StateError('Nothing to undo.');
    }
    final patch = _undoStack.removeLast();
    final inverted = patch.invert();
    final update = await _applyPatch(documentService, inverted);
    _redoStack.add(patch);
    return update;
  }

  Future<IncrementalDocumentUpdate> redo() async {
    final documentService = _ref.read(documentServiceProvider.notifier);
    if (_redoStack.isEmpty) {
      throw StateError('Nothing to redo.');
    }
    final patch = _redoStack.removeLast();
    final update = await _applyPatch(documentService, patch);
    _undoStack.add(patch);
    return update;
  }

  Future<IncrementalDocumentUpdate> _applyPatch(
    DocumentService documentService,
    DocumentPatch patch,
  ) async {
    final snapshot = documentService.snapshot;
    if (snapshot == null) {
      throw StateError('No document loaded.');
    }
    if (snapshot.source != patch.before.source) {
      throw StateError('Document snapshot mismatch; optimistic concurrency failed.');
    }
    final edit = patch.forwardEdit;
    return documentService.applyTextEdit(edit);
  }
}

final commandServiceProvider = Provider<CommandService>(CommandService.new);
