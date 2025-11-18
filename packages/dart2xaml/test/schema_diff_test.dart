import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

void main() {
  group('schema diff', () {
    late WidgetRegistry oldRegistry;
    late WidgetRegistry newRegistry;

    setUp(() {
      oldRegistry = WidgetRegistry.fromJson('''
{
  "namespaces": [
    {"prefix": "", "uri": "urn:test", "package": "package:test/widgets.dart"}
  ],
  "widgets": [
    {
      "tag": "Button",
      "class": "Button",
      "import": "package:test/widgets.dart",
      "properties": {
        "Text": {"name": "Text", "type": "String", "required": true}
      }
    }
  ]
}
''');
      newRegistry = WidgetRegistry.fromJson('''
{
  "namespaces": [
    {"prefix": "", "uri": "urn:test", "package": "package:test/widgets.dart"}
  ],
  "widgets": [
    {
      "tag": "Button",
      "class": "Button",
      "import": "package:test/widgets.dart",
      "properties": {
        "Text": {"name": "Text", "type": "String", "required": true},
        "Icon": {"name": "Icon", "type": "Widget"}
      }
    },
    {
      "tag": "Badge",
      "class": "Badge",
      "import": "package:test/widgets.dart"
    }
  ]
}
''');
    });

    test('detects added widgets and properties', () {
      final diff = diffWidgetRegistries(oldRegistry, newRegistry);
      expect(diff.added.single.metadata.tagName, 'Badge');
      final change = diff.changed.single;
      expect(change.propertyDiff.added.map((p) => p.name), contains('Icon'));
    });

    test('detects removed widgets', () {
      final reverse = diffWidgetRegistries(newRegistry, oldRegistry);
      expect(reverse.removed.single.metadata.tagName, 'Badge');
    });
  });
}
