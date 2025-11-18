import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:xaml_editor/xaml_editor.dart';

const _registryJson = '''
{
  "namespaces": [
    {"prefix": "", "uri": "urn:test", "package": "package:test/widgets.dart"}
  ],
  "widgets": [
    {
      "tag": "Root",
      "class": "Root",
      "import": "package:test/widgets.dart",
      "properties": {
        "Title": {"name": "Title", "type": "String", "required": true, "defaultValue": "Hello"},
        "Mode": {"name": "Mode", "type": "DisplayMode", "enumValues": ["light", "dark"]}
      }
    },
    {
      "tag": "Container",
      "class": "Container",
      "import": "package:test/widgets.dart",
      "properties": {
        "Child": {"name": "Child", "type": "Widget", "isChildProperty": true}
      }
    }
  ]
}
''';

const _sampleXaml = '''
<Root xmlns="urn:test" xmlns:x="urn:fx" x:Name="RootNode" Title="Hi">
  <Container x:Name="Panel" />
</Root>
''';

void main() {
  group('DesignMetadataService', () {
    late ProviderContainer container;
    late DesignMetadataService metadataService;
    late DocumentService documentService;
    late SchemaService schemaService;

    setUp(() async {
      container = ProviderContainer();
      metadataService = container.read(designMetadataServiceProvider);
      documentService = container.read(documentServiceProvider.notifier);
      schemaService = container.read(schemaServiceProvider.notifier);
      await schemaService.loadRegistryFromJson(_registryJson);
      await documentService.loadFromText(_sampleXaml);
    });

    tearDown(() {
      container.dispose();
    });

    test('returns property descriptors for node', () {
      final metadata = metadataService.metadataForNode('RootNode');
      expect(metadata, isNotNull);
      expect(metadata!.properties.map((p) => p.name),
          containsAll(['Title', 'Mode']));
      final title = metadata.properties.firstWhere((p) => p.name == 'Title');
      expect(title.isRequired, isTrue);
      expect(title.defaultValue, 'Hello');
      final mode = metadata.properties.firstWhere((p) => p.name == 'Mode');
      expect(mode.enumValues, ['light', 'dark']);
    });

    test('derives metadata based on selection provider', () {
      final selection = container.read(selectionServiceProvider.notifier);
      selection.selectNode('Panel');
      final selectedMetadata = container.read(selectedNodeMetadataProvider);
      expect(selectedMetadata, isNotNull);
      expect(selectedMetadata!.tagName, 'Container');
    });
  });
}
