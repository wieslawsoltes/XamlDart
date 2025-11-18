import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';

import 'document_tree.dart';
import 'document_utils.dart';

@immutable
class DocumentSnapshot {
  const DocumentSnapshot({
    required this.document,
    required this.source,
    required this.ast,
  });

  final dart2xaml.XamlDocument document;
  final String source;
  final DocumentAst ast;

  bool get hasDocument => true;

  List<DocumentNodeSummary> get outline => ast.outline;

  DocumentNodeSummary? summaryById(String id) => ast.summaryById(id);

  List<DocumentNodeSummary> breadcrumbsFor(String id) => ast.breadcrumbsFor(id);

  String? nodeIdForNode(dart2xaml.XamlNode node) => ast.nodeIdFor(node);

  NodeInspection? inspect(String id) {
    final node = ast.nodeById(id);
    if (node == null) {
      return null;
    }
    final summary = ast.summaryById(id);
    final displayName = summary?.displayName ?? id;
    final element = node.element;
    if (element != null) {
      return NodeInspection(
        id: id,
        kind: DocumentNodeKind.element,
        displayName: displayName,
        tagName: element.qualifiedName,
        namespaceUri: element.namespaceUri,
        properties: describeProperties(element.properties),
        directives: describeDirectives(element.directives),
      );
    }
    final propertyElement = node.propertyElement;
    if (propertyElement != null) {
      final owner = propertyElement.ownerName;
      final tagName = '$owner.${propertyElement.name}';
      return NodeInspection(
        id: id,
        kind: DocumentNodeKind.propertyElement,
        displayName: displayName,
        tagName: tagName,
        namespaceUri: propertyElement.namespaceUri,
        properties: describeProperties(propertyElement.properties),
        directives: describeDirectives(propertyElement.directives),
      );
    }
    final textNode = node.textNode;
    if (textNode != null) {
      return NodeInspection(
        id: id,
        kind: DocumentNodeKind.text,
        displayName: displayName,
        tagName: '#text',
        namespaceUri: '',
        properties: {'text': textNode.text},
        directives: const {},
      );
    }
    return null;
  }
}

@immutable
class NodeInspection {
  const NodeInspection({
    required this.id,
    required this.kind,
    required this.displayName,
    required this.tagName,
    required this.namespaceUri,
    required this.properties,
    required this.directives,
  });

  final String id;
  final DocumentNodeKind kind;
  final String displayName;
  final String tagName;
  final String namespaceUri;
  final Map<String, String> properties;
  final Map<String, String> directives;
}
