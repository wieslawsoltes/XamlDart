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
        "Title": {"name": "Title", "type": "String", "required": true}
      }
    },
    {
      "tag": "TextLeaf",
      "class": "TextLeaf",
      "import": "package:test/widgets.dart",
      "canAcceptChildren": false,
      "properties": {
        "Text": {"name": "Text", "type": "String"},
        "IsEnabled": {"name": "IsEnabled", "type": "bool", "supportsBinding": false}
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

void main() {
  group('ValidationService', () {
    late ProviderContainer container;
    late DocumentService documentService;
    late ValidationService validationService;
    late SchemaService schemaService;

    setUp(() async {
      container = ProviderContainer();
      documentService = container.read(documentServiceProvider.notifier);
      validationService = container.read(validationServiceProvider);
      schemaService = container.read(schemaServiceProvider.notifier);
      await schemaService.loadRegistryFromJson(_registryJson);
    });

    tearDown(() {
      container.dispose();
    });

    Future<List<ValidationDiagnostic>> _validate(String xaml) async {
      await documentService.loadFromText(xaml);
      return validationService.validate();
    }

    test('flags unknown elements', () async {
      final diagnostics = await _validate('<Unknown xmlns="urn:test" />');
      expect(diagnostics.any((d) => d.message.contains('Unknown element')),
          isTrue);
    });

    test('rejects children for leaf widgets', () async {
      final diagnostics = await _validate(
          '<TextLeaf xmlns="urn:test"><TextLeaf xmlns="urn:test" /></TextLeaf>');
      expect(
        diagnostics.any((d) =>
            d.message.contains('cannot contain direct element children')),
        isTrue,
      );
    });

    test('flags unknown properties and missing required ones', () async {
      final diagnostics =
          await _validate('<Root xmlns="urn:test" Foo="Bar" />');
      expect(diagnostics.any((d) => d.message.contains('Unknown property Foo')),
          isTrue);
      expect(diagnostics.any((d) => d.message.contains('required for Root')),
          isTrue);
    });

    test('disallows bindings for locked properties', () async {
      final diagnostics = await _validate(
          '<TextLeaf xmlns="urn:test" IsEnabled="{bind path=IsReady}" />');
      expect(
        diagnostics.any((d) => d.message.contains('does not support bindings')),
        isTrue,
      );
    });
  });
}
