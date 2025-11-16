import 'package:dart2xaml/dart2xaml.dart';
import 'package:dart2xaml/src/viewmodel_descriptor_builder.dart';
import 'package:test/test.dart';

void main() {
  test('buildViewModelDescriptor honors binding result kinds', () {
    final document = _documentWithBindings([
      BindingUsage(
        binding: BindingExpression(path: 'count'),
        propertyType: 'int',
        location: XamlLocation.unknown,
        resultKind: BindingResultKind.listenable,
        listenableValueType: 'int',
      ),
      BindingUsage(
        binding: BindingExpression(path: 'title'),
        propertyType: 'String',
        location: XamlLocation.unknown,
        resultKind: BindingResultKind.value,
      ),
      BindingUsage(
        binding: BindingExpression(path: 'increment'),
        propertyType: 'Command',
        location: XamlLocation.unknown,
        resultKind: BindingResultKind.command,
      ),
    ]);

    final descriptor = buildViewModelDescriptor(document);
    expect(descriptor, isNotNull);
    expect(descriptor!.listenables, hasLength(1));
    expect(descriptor.listenables.first.path, 'count');
    expect(descriptor.listenables.first.valueType, 'int');
    expect(descriptor.values.map((value) => value.path), contains('title'));
    expect(descriptor.commands.map((command) => command.name),
        contains('increment'));
  });
}

AnalyzedDocument _documentWithBindings(List<BindingUsage> bindings) {
  final root = AnalyzedElement(
    node: const ElementNode(namespaceUri: 'urn:test', name: 'Root'),
    metadata: const WidgetMetadata(
      tagName: 'Root',
      dartClass: 'RootWidget',
      importUri: 'package:test/root.dart',
    ),
    properties: const [],
    children: const [],
  );
  return AnalyzedDocument(
    root: root,
    dataType: const DirectiveTypeReference(typeName: 'CounterVM'),
    bindings: bindings,
  );
}
