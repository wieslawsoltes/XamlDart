import 'package:editor_shell/src/toolbox/toolbox_controller.dart';
import 'package:editor_shell/src/toolbox/toolbox_persistence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ToolboxController', () {
    test('restore hydrates favorites and recents', () async {
      final persistence = InMemoryToolboxPersistence();
      await persistence.writeFavoriteIds({'button', 'text-box'});
      await persistence.writeRecentIds(['row', 'column']);

      final controller = ToolboxController(persistence: persistence);
      expect(controller.state.isInitialized, isFalse);

      await controller.restore();

      expect(controller.state.isInitialized, isTrue);
      expect(controller.state.favoriteIds, containsAll({'button', 'text-box'}));
      expect(controller.state.recentIds, ['row', 'column']);
    });

    test('toggleFavorite updates persistence', () async {
      final persistence = InMemoryToolboxPersistence();
      final controller = ToolboxController(persistence: persistence);

      await controller.toggleFavorite('button');
      expect(controller.state.favoriteIds, contains('button'));

      await controller.toggleFavorite('button');
      expect(controller.state.favoriteIds, isEmpty);
    });

    test('markUsed keeps list ordered and capped', () async {
      final persistence = InMemoryToolboxPersistence();
      final controller = ToolboxController(persistence: persistence);

      const items = [
        'a',
        'b',
        'c',
        'd',
        'e',
        'f',
        'g',
        'h',
        'i',
      ];
      for (final item in items) {
        await controller.markUsed(item);
      }
      expect(controller.state.recentIds.length, 8);
      expect(controller.state.recentIds.first, 'i');
      expect(controller.state.recentIds.contains('a'), isFalse);

      await controller.markUsed('c');
      expect(controller.state.recentIds.first, 'c');
    });

    test('clearRecents removes all entries', () async {
      final persistence = InMemoryToolboxPersistence();
      final controller = ToolboxController(persistence: persistence);
      await controller.markUsed('button');
      await controller.clearRecents();
      expect(controller.state.recentIds, isEmpty);
    });
  });
}
