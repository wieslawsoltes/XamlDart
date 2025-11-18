import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';

import '../document/document_snapshot.dart';
import '../document/document_tree_editor.dart';
import '../document/xaml_node_mutations.dart';
import 'element_blueprint.dart';

class DocumentCommandContext {
  DocumentCommandContext({required this.snapshot});

  final DocumentSnapshot snapshot;

  DocumentTreeEditor get editor => DocumentTreeEditor(snapshot);
}

@immutable
class PropertyAssignment {
  const PropertyAssignment({
    required this.name,
    this.ownerName,
    this.ownerNamespacePrefix,
    this.ownerNamespaceUri,
    this.value,
  });

  final String name;
  final String? ownerName;
  final String? ownerNamespacePrefix;
  final String? ownerNamespaceUri;
  final String? value;

  bool matches(dart2xaml.PropertyNode property) {
    return property.name == name &&
        property.ownerName == ownerName &&
        property.ownerNamespacePrefix == ownerNamespacePrefix &&
        property.ownerNamespaceUri == ownerNamespaceUri;
  }

  dart2xaml.PropertyNode toPropertyNode() {
    return dart2xaml.PropertyNode(
      name: name,
      ownerName: ownerName,
      ownerNamespacePrefix: ownerNamespacePrefix,
      ownerNamespaceUri: ownerNamespaceUri,
      value: dart2xaml.LiteralValue(value ?? ''),
    );
  }
}

abstract class EditorCommand {
  const EditorCommand({required this.description});

  final String description;

  Future<dart2xaml.XamlDocument> execute(DocumentCommandContext context);
}

class InsertElementCommand extends EditorCommand {
  InsertElementCommand({
    required this.parentId,
    required this.blueprint,
    this.index,
  }) : super(description: 'Insert ${blueprint.name}');

  final String parentId;
  final ElementBlueprint blueprint;
  final int? index;

  @override
  Future<dart2xaml.XamlDocument> execute(
    DocumentCommandContext context,
  ) async {
    final child = blueprint.build();
    return context.editor.insertChild(
      parentId: parentId,
      child: child,
      index: index,
    );
  }
}

class DeleteNodeCommand extends EditorCommand {
  DeleteNodeCommand({required this.nodeId})
      : super(description: 'Delete $nodeId');

  final String nodeId;

  @override
  Future<dart2xaml.XamlDocument> execute(
    DocumentCommandContext context,
  ) async {
    return context.editor.removeNode(nodeId);
  }
}

class UpdatePropertyCommand extends EditorCommand {
  UpdatePropertyCommand({
    required this.nodeId,
    required this.assignment,
  }) : super(description: 'Update ${assignment.name}');

  final String nodeId;
  final PropertyAssignment assignment;

  @override
  Future<dart2xaml.XamlDocument> execute(
    DocumentCommandContext context,
  ) async {
    return context.editor.updateElement(nodeId, (element) {
      final properties = element.properties.toList();
      final index = properties.indexWhere(assignment.matches);
      if (assignment.value == null) {
        if (index != -1) {
          properties.removeAt(index);
        }
        return cloneElementNode(element, properties: properties);
      }
      final propertyNode = assignment.toPropertyNode();
      if (index == -1) {
        properties.add(propertyNode);
      } else {
        properties[index] = propertyNode;
      }
      return cloneElementNode(element, properties: properties);
    });
  }
}

class TransformElementCommand extends EditorCommand {
  TransformElementCommand({
    required this.nodeId,
    this.newName,
    this.newNamespaceUri,
    this.newNamespacePrefix,
  }) : super(description: 'Transform $nodeId');

  final String nodeId;
  final String? newName;
  final String? newNamespaceUri;
  final String? newNamespacePrefix;

  @override
  Future<dart2xaml.XamlDocument> execute(
    DocumentCommandContext context,
  ) async {
    return context.editor.updateElement(nodeId, (element) {
      return cloneElementNode(
        element,
        name: newName ?? element.name,
        namespaceUri: newNamespaceUri ?? element.namespaceUri,
        namespacePrefix: newNamespacePrefix ?? element.namespacePrefix,
      );
    });
  }
}
