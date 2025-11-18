import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';

import 'document_snapshot.dart';
import 'document_tree.dart';
import 'document_utils.dart';

@immutable
class DocumentDiff {
  const DocumentDiff({
    this.addedNodes = const [],
    this.removedNodes = const [],
    this.updatedNodes = const [],
  });

  final List<NodeAddedDiff> addedNodes;
  final List<NodeRemovedDiff> removedNodes;
  final List<NodeUpdatedDiff> updatedNodes;

  bool get isEmpty =>
      addedNodes.isEmpty && removedNodes.isEmpty && updatedNodes.isEmpty;

  DocumentDiff invert() => DocumentDiff(
        addedNodes: removedNodes
            .map((entry) => entry.asAddition())
            .toList(growable: false),
        removedNodes: addedNodes
            .map((entry) => entry.asRemoval())
            .toList(growable: false),
        updatedNodes:
            updatedNodes.map((entry) => entry.invert()).toList(growable: false),
      );
}

@immutable
abstract class DocumentDiffOperation {
  const DocumentDiffOperation({
    required this.nodeId,
    required this.kind,
  });

  final String nodeId;
  final DocumentNodeKind kind;
}

class NodeAddedDiff extends DocumentDiffOperation {
  const NodeAddedDiff({
    required super.nodeId,
    required super.kind,
    required this.parentId,
    required this.index,
    required this.node,
  });

  final String? parentId;
  final int index;
  final dart2xaml.XamlNode node;

  NodeRemovedDiff asRemoval() => NodeRemovedDiff(
        nodeId: nodeId,
        kind: kind,
        parentId: parentId,
        index: index,
        node: node,
      );
}

class NodeRemovedDiff extends DocumentDiffOperation {
  const NodeRemovedDiff({
    required super.nodeId,
    required super.kind,
    required this.parentId,
    required this.index,
    required this.node,
  });

  final String? parentId;
  final int index;
  final dart2xaml.XamlNode node;

  NodeAddedDiff asAddition() => NodeAddedDiff(
        nodeId: nodeId,
        kind: kind,
        parentId: parentId,
        index: index,
        node: node,
      );
}

@immutable
class ValueChange {
  const ValueChange({
    required this.previous,
    required this.next,
  });

  final String? previous;
  final String? next;

  ValueChange invert() => ValueChange(previous: next, next: previous);
}

class NodeUpdatedDiff extends DocumentDiffOperation {
  const NodeUpdatedDiff({
    required super.nodeId,
    required super.kind,
    this.propertyChanges = const {},
    this.directiveChanges = const {},
    this.textChange,
  });

  final Map<String, ValueChange> propertyChanges;
  final Map<String, ValueChange> directiveChanges;
  final ValueChange? textChange;

  bool get hasChanges =>
      propertyChanges.isNotEmpty ||
      directiveChanges.isNotEmpty ||
      textChange != null;

  NodeUpdatedDiff invert() => NodeUpdatedDiff(
        nodeId: nodeId,
        kind: kind,
        propertyChanges: _invertChanges(propertyChanges),
        directiveChanges: _invertChanges(directiveChanges),
        textChange: textChange?.invert(),
      );
}

DocumentDiff diffDocumentSnapshots(
  DocumentSnapshot previous,
  DocumentSnapshot next, {
  Set<String>? scopedNodeIds,
}) {
  final prevAst = previous.ast;
  final nextAst = next.ast;
  final prevIds = prevAst.nodeIds.toSet();
  final nextIds = nextAst.nodeIds.toSet();
  final addedIds = nextIds.difference(prevIds);
  final removedIds = prevIds.difference(nextIds);
  final sharedIds = prevIds.intersection(nextIds);

  final addedNodes = <NodeAddedDiff>[];
  final removedNodes = <NodeRemovedDiff>[];
  final updatedNodes = <NodeUpdatedDiff>[];

  bool includeNode(String nodeId, String? parentId) {
    if (scopedNodeIds == null || scopedNodeIds.isEmpty) {
      return true;
    }
    if (scopedNodeIds.contains(nodeId)) {
      return true;
    }
    if (parentId != null && scopedNodeIds.contains(parentId)) {
      return true;
    }
    return false;
  }

  for (final id in addedIds) {
    final node = nextAst.nodeById(id);
    if (node == null || !includeNode(id, node.parentId)) {
      continue;
    }
    final parentId = node.parentId;
    final index = parentId == null ? 0 : nextAst.childIndex(parentId, id);
    addedNodes.add(
      NodeAddedDiff(
        nodeId: id,
        kind: node.kind,
        parentId: parentId,
        index: index,
        node: node.node,
      ),
    );
  }

  for (final id in removedIds) {
    final node = prevAst.nodeById(id);
    if (node == null || !includeNode(id, node.parentId)) {
      continue;
    }
    final parentId = node.parentId;
    final index = parentId == null ? 0 : prevAst.childIndex(parentId, id);
    removedNodes.add(
      NodeRemovedDiff(
        nodeId: id,
        kind: node.kind,
        parentId: parentId,
        index: index,
        node: node.node,
      ),
    );
  }

  for (final id in sharedIds) {
    final prevNode = prevAst.nodeById(id);
    final nextNode = nextAst.nodeById(id);
    if (prevNode == null || nextNode == null) {
      continue;
    }
    final includeCurrent = includeNode(id, nextNode.parentId) ||
        includeNode(id, prevNode.parentId);
    if (!includeCurrent) {
      continue;
    }

    if (_isStructuralChange(prevNode, nextNode)) {
      final removalAllowed = includeNode(id, prevNode.parentId);
      final additionAllowed = includeNode(id, nextNode.parentId);
      if (removalAllowed) {
        final parentId = prevNode.parentId;
        final index = parentId == null ? 0 : prevAst.childIndex(parentId, id);
        removedNodes.add(
          NodeRemovedDiff(
            nodeId: id,
            kind: prevNode.kind,
            parentId: parentId,
            index: index,
            node: prevNode.node,
          ),
        );
      }
      if (additionAllowed) {
        final parentId = nextNode.parentId;
        final index = parentId == null ? 0 : nextAst.childIndex(parentId, id);
        addedNodes.add(
          NodeAddedDiff(
            nodeId: id,
            kind: nextNode.kind,
            parentId: parentId,
            index: index,
            node: nextNode.node,
          ),
        );
      }
      continue;
    }

    final nodeDiff = _diffNode(prevNode, nextNode);
    if (nodeDiff != null && nodeDiff.hasChanges) {
      updatedNodes.add(nodeDiff);
    }
  }

  return DocumentDiff(
    addedNodes: addedNodes,
    removedNodes: removedNodes,
    updatedNodes: updatedNodes,
  );
}

NodeUpdatedDiff? _diffNode(
  DocumentAstNode previous,
  DocumentAstNode next,
) {
  if (previous.kind == DocumentNodeKind.element) {
    final prevElement = previous.element!;
    final nextElement = next.element!;
    final propertyChanges = _diffStringMaps(
      describeProperties(prevElement.properties),
      describeProperties(nextElement.properties),
    );
    final directiveChanges = _diffStringMaps(
      describeDirectives(prevElement.directives),
      describeDirectives(nextElement.directives),
    );
    if (propertyChanges.isEmpty && directiveChanges.isEmpty) {
      return null;
    }
    return NodeUpdatedDiff(
      nodeId: previous.id,
      kind: DocumentNodeKind.element,
      propertyChanges: propertyChanges,
      directiveChanges: directiveChanges,
    );
  }
  if (previous.kind == DocumentNodeKind.propertyElement) {
    final prevProp = previous.propertyElement!;
    final nextProp = next.propertyElement!;
    final propertyChanges = _diffStringMaps(
      describeProperties(prevProp.properties),
      describeProperties(nextProp.properties),
    );
    final directiveChanges = _diffStringMaps(
      describeDirectives(prevProp.directives),
      describeDirectives(nextProp.directives),
    );
    if (propertyChanges.isEmpty && directiveChanges.isEmpty) {
      return null;
    }
    return NodeUpdatedDiff(
      nodeId: previous.id,
      kind: DocumentNodeKind.propertyElement,
      propertyChanges: propertyChanges,
      directiveChanges: directiveChanges,
    );
  }
  if (previous.kind == DocumentNodeKind.text) {
    final prevText = previous.textNode?.text ?? '';
    final nextText = next.textNode?.text ?? '';
    if (prevText == nextText) {
      return null;
    }
    return NodeUpdatedDiff(
      nodeId: previous.id,
      kind: DocumentNodeKind.text,
      textChange: ValueChange(previous: prevText, next: nextText),
    );
  }
  return null;
}

bool _isStructuralChange(DocumentAstNode previous, DocumentAstNode next) {
  if (previous.kind != next.kind) {
    return true;
  }
  if (previous.kind == DocumentNodeKind.element) {
    final prevElement = previous.element!;
    final nextElement = next.element!;
    return prevElement.namespaceUri != nextElement.namespaceUri ||
        prevElement.name != nextElement.name ||
        prevElement.isDirective != nextElement.isDirective;
  }
  if (previous.kind == DocumentNodeKind.propertyElement) {
    final prevProp = previous.propertyElement!;
    final nextProp = next.propertyElement!;
    return prevProp.ownerName != nextProp.ownerName ||
        prevProp.name != nextProp.name ||
        prevProp.namespaceUri != nextProp.namespaceUri;
  }
  return false;
}

Map<String, ValueChange> _diffStringMaps(
  Map<String, String> previous,
  Map<String, String> next,
) {
  final result = <String, ValueChange>{};
  final keys = <String>{...previous.keys, ...next.keys};
  for (final key in keys) {
    final prevValue = previous[key];
    final nextValue = next[key];
    if (prevValue == nextValue) {
      continue;
    }
    result[key] = ValueChange(previous: prevValue, next: nextValue);
  }
  return result;
}

Map<String, ValueChange> _invertChanges(Map<String, ValueChange> changes) {
  final result = <String, ValueChange>{};
  changes.forEach((key, value) {
    result[key] = value.invert();
  });
  return result;
}
