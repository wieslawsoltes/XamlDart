import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  group('SelectionService', () {
    late ProviderContainer container;
    late SelectionService selectionService;
    late DocumentService documentService;

    const sample = '''
<Column x:Name="Root">
  <RowDefinitionCollection x:Name="Definitions">
    <RowDefinition x:Name="Row1" />
    <RowDefinition x:Name="Row2" />
  </RowDefinitionCollection>
  <StackPanel x:Name="Panel">
    <TextBlock x:Name="TextA" />
    <TextBlock x:Name="TextB" />
    <TextBlock x:Name="TextC" />
  </StackPanel>
</Column>
''';

    setUp(() async {
      container = ProviderContainer();
      selectionService = container.read(selectionServiceProvider.notifier);
      documentService = container.read(documentServiceProvider.notifier);
      await documentService.loadFromText(sample);
    });

    tearDown(() {
      container.dispose();
    });

    test('selectNode chooses primary node and breadcrumbs', () {
      selectionService.selectNode('Panel');
      final state = container.read(selectionServiceProvider);
      expect(state.primaryId, 'Panel');
      expect(state.nodeIds, ['Panel']);
      expect(state.breadcrumbs.map((b) => b.id).toList(), ['Root', 'Panel']);
    });

    test('extendSelection adds node without clearing previous', () {
      selectionService.selectNode('TextA');
      selectionService.extendSelection('TextB');
      final state = container.read(selectionServiceProvider);
      expect(state.nodeIds, containsAll(['TextA', 'TextB']));
      expect(state.isMultiSelect, isTrue);
      expect(state.focusedId, 'TextB');
    });

    test('range selection spans outline order', () {
      selectionService.selectNode('TextA');
      selectionService.rangeSelectTo('TextC');
      final state = container.read(selectionServiceProvider);
      expect(state.nodeIds, ['TextA', 'TextB', 'TextC']);
    });

    test('hierarchical navigation walks parents, children, and siblings', () {
      selectionService.selectNode('Panel');
      selectionService.selectFirstChild();
      var state = container.read(selectionServiceProvider);
      expect(state.primaryId, 'TextA');

      selectionService.selectNextSibling();
      state = container.read(selectionServiceProvider);
      expect(state.primaryId, 'TextB');

      selectionService.selectPreviousSibling();
      state = container.read(selectionServiceProvider);
      expect(state.primaryId, 'TextA');

      selectionService.selectParent();
      state = container.read(selectionServiceProvider);
      expect(state.primaryId, 'Panel');
    });

    test('notifies listeners and records history', () {
      final events = <SelectionState>[];
      void listener(SelectionState state) => events.add(state);

      selectionService.addSelectionListener(listener);
      selectionService.selectNode('TextA');
      selectionService.selectNode('TextB');
      selectionService.removeSelectionListener(listener);
      selectionService.clear();

      expect(events.length, 2);
      expect(events.first.primaryId, 'TextA');
      expect(events.last.primaryId, 'TextB');
      expect(selectionService.recentSelections.length, greaterThanOrEqualTo(2));
      expect(selectionService.recentSelections.last.primaryId, isNull);
    });
  });
}
