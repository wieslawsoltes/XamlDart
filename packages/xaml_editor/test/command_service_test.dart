import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  group('CommandService', () {
    late ProviderContainer container;
    late DocumentService documentService;
    late CommandService commandService;

    setUp(() {
      container = ProviderContainer();
      documentService = container.read(documentServiceProvider.notifier);
      commandService = container.read(commandServiceProvider);
    });

    tearDown(() {
      container.dispose();
    });

    test('insert command adds new node', () async {
      const base = '<Column x:Name="root"></Column>';
      await documentService.loadFromText(base);

      final command = InsertElementCommand(
        parentId: 'root',
        blueprint: const ElementBlueprint(
          name: 'TextBlock',
          directives: {'Name': 'inserted'},
        ),
      );

      final update = await commandService.run(command);
      expect(
        update.diff.addedNodes.any((node) => node.nodeId == 'inserted'),
        isTrue,
      );
      expect(documentService.snapshot!.source.contains('TextBlock'), isTrue);
    });

    test('delete command removes node', () async {
      const base = '<Column x:Name="root"><Button x:Name="target" /></Column>';
      await documentService.loadFromText(base);

      final command = DeleteNodeCommand(nodeId: 'target');
      final update = await commandService.run(command);

      expect(
        update.diff.removedNodes.any((node) => node.nodeId == 'target'),
        isTrue,
      );
      expect(documentService.snapshot!.source.contains('target'), isFalse);
    });

    test('update property command changes attribute', () async {
      const base =
          '<Column x:Name="root"><Button x:Name="target" Content="Hello" /></Column>';
      await documentService.loadFromText(base);

      final command = UpdatePropertyCommand(
        nodeId: 'target',
        assignment: const PropertyAssignment(name: 'Content', value: 'Updated'),
      );

      final update = await commandService.run(command);
      final change = update.diff.updatedNodes
          .firstWhere((node) => node.nodeId == 'target');
      expect(change.propertyChanges['Content']?.next, equals('Updated'));
      expect(documentService.snapshot!.source.contains('Updated'), isTrue);
    });

    test('transform command renames element', () async {
      const base = '<Column x:Name="root"><Button x:Name="target" /></Column>';
      await documentService.loadFromText(base);

      final command = TransformElementCommand(
        nodeId: 'target',
        newName: 'ElevatedButton',
      );

      final update = await commandService.run(command);
      expect(
        update.diff.removedNodes.any((node) => node.nodeId == 'target'),
        isTrue,
      );
      expect(
        update.diff.addedNodes.any((node) => node.nodeId == 'target'),
        isTrue,
      );
      expect(
          documentService.snapshot!.source.contains('ElevatedButton'), isTrue);
    });

    test('undo and redo revert document changes', () async {
      const base = '<Column x:Name="root"></Column>';
      await documentService.loadFromText(base);

      final insert = InsertElementCommand(
        parentId: 'root',
        blueprint: const ElementBlueprint(
          name: 'TextBlock',
          directives: {'Name': 'undoNode'},
        ),
      );

      await commandService.run(insert);
      expect(documentService.snapshot!.source.contains('undoNode'), isTrue);

      final undoUpdate = await commandService.undo();
      expect(undoUpdate.diff.removedNodes.any((node) => node.nodeId == 'undoNode'),
          isTrue);
      expect(documentService.snapshot!.source.contains('undoNode'), isFalse);

      final redoUpdate = await commandService.redo();
      expect(redoUpdate.diff.addedNodes.any((node) => node.nodeId == 'undoNode'),
          isTrue);
      expect(documentService.snapshot!.source.contains('undoNode'), isTrue);
    });
  });
}
