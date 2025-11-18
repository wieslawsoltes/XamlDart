import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;

import 'document_snapshot.dart';
import 'document_tree.dart';
import 'xaml_node_mutations.dart';

class DocumentTreeEditor {
  DocumentTreeEditor(this.snapshot);

  final DocumentSnapshot snapshot;

  dart2xaml.XamlDocument insertChild({
    required String parentId,
    required dart2xaml.XamlNode child,
    int? index,
  }) {
    final parentNode = _requireNode(parentId);
    dart2xaml.XamlNode updatedParent;
    if (parentNode.kind == DocumentNodeKind.element) {
      updatedParent = _insertIntoElement(
        parentNode.element!,
        child,
        index,
      );
    } else if (parentNode.kind == DocumentNodeKind.propertyElement) {
      updatedParent = _insertIntoPropertyElement(
        parentNode.propertyElement!,
        child,
        index,
      );
    } else {
      throw StateError('Cannot insert into node of type ${parentNode.kind}.');
    }
    final root = _bubbleReplacement(parentId, updatedParent);
    return dart2xaml.XamlDocument(root: root);
  }

  dart2xaml.XamlDocument removeNode(String nodeId) {
    final node = _requireNode(nodeId);
    final parentId = snapshot.ast.parentIdOf(nodeId);
    if (parentId == null) {
      throw StateError('Cannot delete the root node.');
    }
    final parentNode = _requireNode(parentId);
    dart2xaml.XamlNode updatedParent;
    if (parentNode.kind == DocumentNodeKind.element) {
      updatedParent = _removeFromElement(parentNode.element!, node.node);
    } else if (parentNode.kind == DocumentNodeKind.propertyElement) {
      updatedParent =
          _removeFromPropertyElement(parentNode.propertyElement!, node.node);
    } else {
      throw StateError('Unsupported parent type ${parentNode.kind}.');
    }
    final root = _bubbleReplacement(parentId, updatedParent);
    return dart2xaml.XamlDocument(root: root);
  }

  dart2xaml.XamlDocument replaceNode(
    String nodeId,
    dart2xaml.XamlNode replacement,
  ) {
    final root = _bubbleReplacement(nodeId, replacement);
    return dart2xaml.XamlDocument(root: root);
  }

  dart2xaml.XamlDocument updateElement(
    String nodeId,
    dart2xaml.ElementNode Function(dart2xaml.ElementNode element) transform,
  ) {
    final node = _requireNode(nodeId);
    if (node.kind != DocumentNodeKind.element) {
      throw StateError('Node "$nodeId" is not an element.');
    }
    final updated = transform(node.element!);
    final root = _bubbleReplacement(nodeId, updated);
    return dart2xaml.XamlDocument(root: root);
  }

  dart2xaml.ElementNode _bubbleReplacement(
    String nodeId,
    dart2xaml.XamlNode replacement,
  ) {
    var currentId = nodeId;
    var currentNode = replacement;
    while (true) {
      final parentId = snapshot.ast.parentIdOf(currentId);
      if (parentId == null) {
        if (currentNode is! dart2xaml.ElementNode) {
          throw StateError('Root replacement must be an ElementNode.');
        }
        return currentNode;
      }
      final parentNode = _requireNode(parentId);
      dart2xaml.XamlNode updatedParent;
      if (parentNode.kind == DocumentNodeKind.element) {
        updatedParent = _replaceChildInElement(
          parentNode.element!,
          currentId,
          currentNode,
        );
      } else if (parentNode.kind == DocumentNodeKind.propertyElement) {
        updatedParent = _replaceChildInPropertyElement(
          parentNode.propertyElement!,
          currentId,
          currentNode,
        );
      } else {
        throw StateError('Unsupported parent type ${parentNode.kind}.');
      }
      currentId = parentId;
      currentNode = updatedParent;
    }
  }

  dart2xaml.ElementNode _insertIntoElement(
    dart2xaml.ElementNode element,
    dart2xaml.XamlNode child,
    int? index,
  ) {
    if (child is dart2xaml.PropertyElementNode) {
      final list = element.propertyElements.toList();
      final insertionIndex =
          index != null ? index.clamp(0, list.length) : list.length;
      list.insert(insertionIndex, child);
      return cloneElementNode(element, propertyElements: list);
    }
    final children = element.children.toList();
    final insertionIndex =
        index != null ? index.clamp(0, children.length) : children.length;
    children.insert(insertionIndex, child);
    return cloneElementNode(element, children: children);
  }

  dart2xaml.PropertyElementNode _insertIntoPropertyElement(
    dart2xaml.PropertyElementNode element,
    dart2xaml.XamlNode child,
    int? index,
  ) {
    final children = element.children.toList();
    final insertionIndex =
        index != null ? index.clamp(0, children.length) : children.length;
    children.insert(insertionIndex, child);
    return clonePropertyElementNode(element, children: children);
  }

  dart2xaml.ElementNode _removeFromElement(
    dart2xaml.ElementNode element,
    dart2xaml.XamlNode target,
  ) {
    if (target is dart2xaml.PropertyElementNode) {
      final propertyElements = element.propertyElements
          .where((node) => !identical(node, target))
          .toList();
      return cloneElementNode(element, propertyElements: propertyElements);
    }
    final children =
        element.children.where((node) => !identical(node, target)).toList();
    return cloneElementNode(element, children: children);
  }

  dart2xaml.PropertyElementNode _removeFromPropertyElement(
    dart2xaml.PropertyElementNode element,
    dart2xaml.XamlNode target,
  ) {
    final children =
        element.children.where((node) => !identical(node, target)).toList();
    return clonePropertyElementNode(element, children: children);
  }

  dart2xaml.ElementNode _replaceChildInElement(
    dart2xaml.ElementNode element,
    String childId,
    dart2xaml.XamlNode replacement,
  ) {
    final childNode = _requireNode(childId).node;
    if (childNode is dart2xaml.PropertyElementNode) {
      final propertyElements = element.propertyElements.map((node) {
        if (identical(node, childNode)) {
          return replacement as dart2xaml.PropertyElementNode;
        }
        return node;
      }).toList();
      return cloneElementNode(element, propertyElements: propertyElements);
    }
    final children = element.children.map((node) {
      if (identical(node, childNode)) {
        return replacement;
      }
      return node;
    }).toList();
    return cloneElementNode(element, children: children);
  }

  dart2xaml.PropertyElementNode _replaceChildInPropertyElement(
    dart2xaml.PropertyElementNode element,
    String childId,
    dart2xaml.XamlNode replacement,
  ) {
    final childNode = _requireNode(childId).node;
    final children = element.children.map((node) {
      if (identical(node, childNode)) {
        return replacement;
      }
      return node;
    }).toList();
    return clonePropertyElementNode(element, children: children);
  }

  DocumentAstNode _requireNode(String id) {
    final node = snapshot.ast.nodeById(id);
    if (node == null) {
      throw ArgumentError('Unknown node id "$id".');
    }
    return node;
  }
}
