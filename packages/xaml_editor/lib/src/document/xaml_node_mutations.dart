import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;

dart2xaml.ElementNode cloneElementNode(
  dart2xaml.ElementNode element, {
  List<dart2xaml.PropertyNode>? properties,
  List<dart2xaml.PropertyElementNode>? propertyElements,
  List<dart2xaml.XamlNode>? children,
  List<dart2xaml.DirectiveNode>? directives,
  String? name,
  String? namespaceUri,
  String? namespacePrefix,
}) {
  return dart2xaml.ElementNode(
    namespaceUri: namespaceUri ?? element.namespaceUri,
    namespacePrefix: namespacePrefix ?? element.namespacePrefix,
    name: name ?? element.name,
    properties: properties ?? element.properties,
    propertyElements: propertyElements ?? element.propertyElements,
    children: children ?? element.children,
    directives: directives ?? element.directives,
    isDirective: element.isDirective,
    location: element.location,
  );
}

dart2xaml.PropertyElementNode clonePropertyElementNode(
  dart2xaml.PropertyElementNode element, {
  List<dart2xaml.PropertyNode>? properties,
  List<dart2xaml.PropertyElementNode>? propertyElements,
  List<dart2xaml.XamlNode>? children,
}) {
  return dart2xaml.PropertyElementNode(
    ownerName: element.ownerName,
    name: element.name,
    namespaceUri: element.namespaceUri,
    namespacePrefix: element.namespacePrefix,
    properties: properties ?? element.properties,
    propertyElements: propertyElements ?? element.propertyElements,
    children: children ?? element.children,
    directives: element.directives,
    location: element.location,
  );
}
