import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;

class ElementBlueprint {
  const ElementBlueprint({
    required this.name,
    this.namespaceUri = 'urn:flutter',
    this.namespacePrefix,
    this.properties = const {},
    this.directives = const {},
  });

  final String name;
  final String namespaceUri;
  final String? namespacePrefix;
  final Map<String, String> properties;
  final Map<String, String> directives;

  dart2xaml.ElementNode build() {
    return dart2xaml.ElementNode(
      namespaceUri: namespaceUri,
      namespacePrefix: namespacePrefix,
      name: name,
      properties: properties.entries
          .map(
            (entry) => dart2xaml.PropertyNode(
              name: entry.key,
              value: dart2xaml.LiteralValue(entry.value),
            ),
          )
          .toList(growable: false),
      propertyElements: const [],
      children: const [],
      directives: directives.entries
          .map(
            (entry) => dart2xaml.DirectiveNode(
              name: entry.key,
              value: dart2xaml.LiteralValue(entry.value),
            ),
          )
          .toList(growable: false),
      isDirective: false,
    );
  }
}
