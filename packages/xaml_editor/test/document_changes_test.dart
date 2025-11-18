import 'dart:async';

import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  group('Document change stream', () {
    late ProviderContainer container;
    late DocumentService documentService;
    late CommandService commandService;

    setUp(() async {
      container = ProviderContainer();
      documentService = container.read(documentServiceProvider.notifier);
      commandService = container.read(commandServiceProvider);
      await documentService.loadFromText('<Column x:Name="root"></Column>');
    });

    tearDown(() {
      container.dispose();
    });

    Future<List<IncrementalDocumentUpdate>> _collectChanges(
      Future<void> Function() action,
    ) async {
      final stream = container.read(documentChangesProvider);
      final events = <IncrementalDocumentUpdate>[];
      final sub = stream.listen(events.add);
      await action();
      await Future<void>.delayed(Duration(milliseconds: 10));
      await sub.cancel();
      return events;
    }

    test('emits change when text edits are applied', () async {
      final events = await _collectChanges(() async {
        await documentService.applyTextEdit(
          DocumentTextEdit(
            start: '<Column x:Name="root">'.length,
            end: '<Column x:Name="root">'.length,
            replacement: '<TextBlock />',
          ),
        );
      });
      expect(events, isNotEmpty);
      expect(events.single.edit.replacement, contains('<TextBlock />'));
    });

    test('emits change when commands update document', () async {
      final events = await _collectChanges(() async {
        await commandService.run(
          InsertElementCommand(
            parentId: 'root',
            blueprint: const ElementBlueprint(
              name: 'TextBlock',
              directives: {'Name': 'cmdNode'},
            ),
          ),
        );
      });
      expect(events, isNotEmpty);
      final edit = events.last.edit;
      expect(edit.replacement, contains('TextBlock'));
    });
  });
}
