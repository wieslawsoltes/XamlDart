import 'package:editor_shell/src/property_grid/property_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  test('buildPropertyFields classifies sections and editor kinds', () {
    const inspection = NodeInspection(
      id: 'ButtonRow',
      kind: DocumentNodeKind.element,
      displayName: 'ButtonRow',
      tagName: 'StackPanel',
      namespaceUri: '',
      properties: {
        'Text': 'Heading',
        'Spacing': '12',
        'Orientation': 'Horizontal',
        'Background': '#FF3366',
        'Command': '{Binding Submit}',
      },
      directives: {
        'x:Name': 'Header',
      },
    );

    final fields = buildPropertyFields(inspection);
    final spacing = fields.firstWhere((field) => field.id == 'Spacing');
    final orientation =
        fields.firstWhere((field) => field.id == 'Orientation');
    final background =
        fields.firstWhere((field) => field.id == 'Background');
    final command = fields.firstWhere((field) => field.id == 'Command');
    final directive = fields.firstWhere((field) => field.id == 'x:Name');

    expect(spacing.section, PropertySection.layout);
    expect(spacing.editorKind, PropertyEditorKind.number);

    expect(orientation.section, PropertySection.layout);
    expect(orientation.editorKind, PropertyEditorKind.enumValue);
    expect(orientation.enumOptions, contains('Horizontal'));

    expect(background.section, PropertySection.appearance);
    expect(background.editorKind, PropertyEditorKind.color);

    expect(command.section, PropertySection.behaviors);
    expect(command.editorKind, PropertyEditorKind.binding);

    expect(directive.section, PropertySection.directives);
  });
}
