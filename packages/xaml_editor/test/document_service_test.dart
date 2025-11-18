import 'package:test/test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  group('DocumentService', () {
    late DocumentService service;

    setUp(() {
      service = DocumentService();
    });

    test('builds outline with property elements and text nodes', () async {
      const xaml = '''
<Column x:Name="root">
  <Column.ChildTransitions>
    <TransitionCollection>
      <EntranceThemeTransition />
    </TransitionCollection>
  </Column.ChildTransitions>
  <TextBlock x:Name="greeting">Hello</TextBlock>
</Column>
''';

      final snapshot = await service.loadFromText(xaml.trim());
      expect(snapshot.ast.rootId, equals('root'));
      expect(
        snapshot.ast.outline.map((summary) => summary.id).toList(),
        containsAll(<String>['root', 'root.ChildTransitions#1', 'greeting']),
      );

      final propertyNode = snapshot.ast.nodeById('root.ChildTransitions#1');
      expect(propertyNode, isNotNull);
      expect(propertyNode!.kind, equals(DocumentNodeKind.propertyElement));

      final textNode = snapshot.ast.nodeById('greeting#text1');
      expect(textNode, isNotNull);
      expect(textNode!.kind, equals(DocumentNodeKind.text));

      final breadcrumbs =
          snapshot.ast.breadcrumbsFor('greeting#text1').map((e) => e.id);
      expect(breadcrumbs, containsAll(<String>['root', 'greeting']));
    });

    test('applyTextEdit reports touched nodes when editing attributes',
        () async {
      const xaml =
          '<Column x:Name="root"><TextBlock x:Name="greeting" Text="Hello" /></Column>';
      await service.loadFromText(xaml);

      final start = xaml.indexOf('Hello');
      final edit = DocumentTextEdit(
        start: start,
        end: start + 'Hello'.length,
        replacement: 'Hello World',
      );

      final update = await service.applyTextEdit(edit);
      expect(update.snapshot.source.contains('Hello World'), isTrue);
      expect(update.touchedNodeIds, contains('greeting'));
      expect(update.affectedNodeIds, containsAll(<String>['greeting', 'root']));
      expect(update.diff.updatedNodes.length, equals(1));
      final nodeChange = update.diff.updatedNodes.single;
      expect(nodeChange.nodeId, equals('greeting'));
      final textChange = nodeChange.propertyChanges['Text'];
      expect(textChange, isNotNull);
      expect(textChange!.previous, equals('Hello'));
      expect(textChange.next, equals('Hello World'));
      expect(update.patch.forwardEdit.start, equals(edit.start));
      expect(update.patch.forwardEdit.end, equals(edit.end));
      expect(update.patch.forwardEdit.replacement, equals(edit.replacement));
      expect(update.patch.reverseEdit.start, equals(edit.start));
      expect(update.patch.reverseEdit.end,
          equals(edit.start + edit.replacement.length));
      expect(update.patch.reverseEdit.replacement, equals('Hello'));
    });

    test('applyTextEdit tracks removed nodes when deleting subtrees', () async {
      const button = '<Button x:Name="removeMe" />';
      const xaml =
          '<Column x:Name="root">$button<TextBlock x:Name="stay" /></Column>';
      await service.loadFromText(xaml);

      final start = xaml.indexOf(button);
      final edit = DocumentTextEdit(
        start: start,
        end: start + button.length,
        replacement: '',
      );

      final update = await service.applyTextEdit(edit);
      expect(update.removedNodeIds, contains('removeMe'));
      expect(update.affectedNodeIds, contains('removeMe'));
      expect(update.snapshot.ast.nodeById('removeMe'), isNull);
      expect(
          update.diff.removedNodes.map((e) => e.nodeId), contains('removeMe'));
      expect(update.diff.addedNodes, isEmpty);
    });

    test('diff captures added nodes when inserting subtrees', () async {
      const base = '<Column x:Name="root"></Column>';
      await service.loadFromText(base);

      final insertText = '<Button x:Name="added" />';
      final edit = DocumentTextEdit(
        start: base.indexOf('</Column>'),
        end: base.indexOf('</Column>'),
        replacement: insertText,
      );

      final update = await service.applyTextEdit(edit);
      expect(update.diff.addedNodes.map((e) => e.nodeId), contains('added'));
      expect(update.snapshot.ast.nodeById('added'), isNotNull);
      final inverted = update.patch.invert();
      expect(inverted.before, equals(update.patch.after));
      expect(inverted.after, equals(update.patch.before));
    });
  });
}
