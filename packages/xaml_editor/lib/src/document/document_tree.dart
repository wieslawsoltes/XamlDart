import 'dart:math' as math;

import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';

/// Enumerates the node categories tracked by the document AST.
enum DocumentNodeKind { element, propertyElement, text }

/// Summary information exposed to outline panes and breadcrumbs.
@immutable
class DocumentNodeSummary {
  const DocumentNodeSummary({
    required this.id,
    required this.displayName,
    required this.depth,
    required this.kind,
  });

  final String id;
  final String displayName;
  final int depth;
  final DocumentNodeKind kind;

  bool get isPropertyElement => kind == DocumentNodeKind.propertyElement;
}

/// Represents a range inside the XAML document.
@immutable
class DocumentRange {
  const DocumentRange({
    required this.start,
    required this.end,
  })  : assert(start >= 0),
        assert(end >= start);

  final int start;
  final int end;

  int get length => end - start;

  DocumentRange expandToAtLeast(int minLength) {
    if (length >= minLength) {
      return this;
    }
    return DocumentRange(start: start, end: start + minLength);
  }

  bool intersects(DocumentRange other) =>
      start < other.end && other.start < end;
}

/// Immutable node entry stored inside the AST index.
@immutable
class DocumentAstNode {
  const DocumentAstNode({
    required this.id,
    required this.kind,
    required this.node,
    required this.parentId,
    required this.childIds,
    required this.previousSiblingId,
    required this.nextSiblingId,
    required this.depth,
  });

  final String id;
  final DocumentNodeKind kind;
  final dart2xaml.XamlNode node;
  final String? parentId;
  final List<String> childIds;
  final String? previousSiblingId;
  final String? nextSiblingId;
  final int depth;

  dart2xaml.ElementNode? get element =>
      node is dart2xaml.ElementNode ? node as dart2xaml.ElementNode : null;

  dart2xaml.PropertyElementNode? get propertyElement =>
      node is dart2xaml.PropertyElementNode
          ? node as dart2xaml.PropertyElementNode
          : null;

  dart2xaml.TextNode? get textNode =>
      node is dart2xaml.TextNode ? node as dart2xaml.TextNode : null;
}

/// Immutable AST and index built from parsed XAML.
class DocumentAst {
  DocumentAst._({
    required this.rootId,
    required Map<String, DocumentAstNode> nodes,
    required Map<String, String?> parents,
    required List<DocumentNodeSummary> outline,
    required List<_NodeLocationEntry> locationIndex,
    required Map<dart2xaml.XamlNode, String> nodeIds,
  })  : _nodes = Map.unmodifiable(nodes),
        _parents = Map.unmodifiable(parents),
        _nodeIds = Map<dart2xaml.XamlNode, String>.unmodifiable(nodeIds),
        _outline = List.unmodifiable(outline),
        _summaries = Map<String, DocumentNodeSummary>.unmodifiable({
          for (final summary in outline) summary.id: summary,
        }),
        _locationIndex = List.unmodifiable(locationIndex);

  final String rootId;
  final Map<String, DocumentAstNode> _nodes;
  final Map<String, String?> _parents;
  final Map<dart2xaml.XamlNode, String> _nodeIds;
  final List<DocumentNodeSummary> _outline;
  final Map<String, DocumentNodeSummary> _summaries;
  final List<_NodeLocationEntry> _locationIndex;

  DocumentAstNode? nodeById(String id) => _nodes[id];

  String? parentIdOf(String id) => _parents[id];

  Iterable<String> childIdsOf(String id) => _nodes[id]?.childIds ?? const [];

  String? previousSiblingOf(String id) => _nodes[id]?.previousSiblingId;

  String? nextSiblingOf(String id) => _nodes[id]?.nextSiblingId;

  String? nodeIdFor(dart2xaml.XamlNode node) => _nodeIds[node];

  Iterable<String> get nodeIds => _nodes.keys;

  Iterable<DocumentAstNode> get nodes => _nodes.values;

  DocumentNodeSummary? summaryById(String id) => _summaries[id];

  List<DocumentNodeSummary> get outline => _outline;

  List<DocumentNodeSummary> breadcrumbsFor(String id) {
    final crumbs = <DocumentNodeSummary>[];
    var currentId = id;
    final visited = <String>{};
    while (true) {
      if (!visited.add(currentId)) {
        break;
      }
      final summary = _summaries[currentId];
      if (summary != null) {
        crumbs.add(summary);
      }
      final node = _nodes[currentId];
      final parentId = node?.parentId;
      if (parentId == null) {
        break;
      }
      currentId = parentId;
    }
    return crumbs.reversed.toList(growable: false);
  }

  Iterable<String> ancestorChain(String id) sync* {
    var current = _nodes[id];
    final visited = <String>{};
    while (current != null) {
      final parentId = current.parentId;
      if (parentId == null || !visited.add(parentId)) {
        break;
      }
      yield parentId;
      current = _nodes[parentId];
    }
  }

  Set<String> nodesIntersectingRange(DocumentRange range) {
    if (_locationIndex.isEmpty) {
      return <String>{};
    }
    final normalized = range.expandToAtLeast(1);
    final result = <String>{};
    final startIndex = math.max(
      0,
      _lowerBound(_locationIndex, normalized.start) - 1,
    );
    for (var i = startIndex; i < _locationIndex.length; i++) {
      final entry = _locationIndex[i];
      if (entry.start > normalized.end) {
        break;
      }
      if (entry.range.intersects(normalized)) {
        result.add(entry.id);
      }
    }
    return result;
  }

  String? nearestNodeToOffset(int offset) {
    if (_locationIndex.isEmpty) {
      return null;
    }
    final idx = _lowerBound(_locationIndex, offset);
    String? bestId;
    int? bestDistance;

    void consider(int index) {
      if (index < 0 || index >= _locationIndex.length) {
        return;
      }
      final entry = _locationIndex[index];
      final distance = (entry.start - offset).abs();
      if (bestDistance == null || distance < bestDistance!) {
        bestDistance = distance;
        bestId = entry.id;
      }
    }

    consider(idx);
    consider(idx - 1);
    return bestId;
  }

  int childIndex(String parentId, String childId) {
    final parent = _nodes[parentId];
    if (parent == null) {
      return -1;
    }
    return parent.childIds.indexOf(childId);
  }
}

/// Builds the immutable [DocumentAst] and supporting indexes.
class DocumentAstBuilder {
  DocumentAst build(dart2xaml.XamlDocument document) {
    final context = _BuildContext();
    context.addElement(
      document.root,
      parentId: null,
      depth: 0,
    );
    return context.build();
  }
}

class _BuildContext {
  final Map<String, _MutableNodeEntry> _nodes = {};
  final Map<String, String?> _parents = {};
  final Map<dart2xaml.XamlNode, String> _nodeIds = {};
  final List<DocumentNodeSummary> _outline = [];
  final List<_NodeLocationEntry> _locations = [];
  final _NodeIdAllocator _idAllocator = _NodeIdAllocator();
  final Map<String, int> _textOrdinals = {};
  final Map<String, Map<String, int>> _propertyOrdinals = {};
  int _childOrderSeed = 0;
  String? _rootId;

  void addElement(
    dart2xaml.ElementNode element, {
    required String? parentId,
    required int depth,
  }) {
    final id = _idAllocator.elementId(element);
    final entry = _MutableNodeEntry(
      id: id,
      kind: DocumentNodeKind.element,
      node: element,
      parentId: parentId,
      depth: depth,
    );
    _registerEntry(entry);
    _nodeIds[element] = id;
    if (parentId == null) {
      _rootId ??= id;
    } else {
      _appendChild(parentId, id);
    }
    _outline.add(
      DocumentNodeSummary(
        id: id,
        displayName: _describeElement(element, id),
        depth: depth,
        kind: DocumentNodeKind.element,
      ),
    );
    _addOrderedChildren(
      propertyElements: element.propertyElements,
      children: element.children,
      parentId: id,
      childDepth: depth + 1,
    );
  }

  void addPropertyElement(
    dart2xaml.PropertyElementNode property, {
    required String parentId,
    required int depth,
  }) {
    final id = _nextPropertyId(parentId, property.name);
    final entry = _MutableNodeEntry(
      id: id,
      kind: DocumentNodeKind.propertyElement,
      node: property,
      parentId: parentId,
      depth: depth,
    );
    _registerEntry(entry);
    _nodeIds[property] = id;
    _appendChild(parentId, id);
    _outline.add(
      DocumentNodeSummary(
        id: id,
        displayName: _describePropertyElement(property),
        depth: depth,
        kind: DocumentNodeKind.propertyElement,
      ),
    );
    _addOrderedChildren(
      propertyElements: property.propertyElements,
      children: property.children,
      parentId: id,
      childDepth: depth + 1,
    );
  }

  void addTextNode(
    dart2xaml.TextNode text, {
    required String parentId,
    required int depth,
  }) {
    final id = _nextTextId(parentId);
    final entry = _MutableNodeEntry(
      id: id,
      kind: DocumentNodeKind.text,
      node: text,
      parentId: parentId,
      depth: depth,
    );
    _registerEntry(entry);
    _appendChild(parentId, id);
  }

  void _addOrderedChildren({
    required Iterable<dart2xaml.PropertyElementNode> propertyElements,
    required Iterable<dart2xaml.XamlNode> children,
    required String parentId,
    required int childDepth,
  }) {
    final candidates = <_ChildCandidate>[];
    for (final property in propertyElements) {
      candidates.add(
        _ChildCandidate.property(
          property,
          order: _childOrderSeed++,
          start: _locationStart(property.location),
        ),
      );
    }
    for (final child in children) {
      candidates.add(
        _ChildCandidate.node(
          child,
          order: _childOrderSeed++,
          start: _locationStart(child.location),
        ),
      );
    }
    candidates.sort();
    for (final candidate in candidates) {
      candidate.when(
        propertyElement: (target) => addPropertyElement(
          target,
          parentId: parentId,
          depth: childDepth,
        ),
        element: (target) => addElement(
          target,
          parentId: parentId,
          depth: childDepth,
        ),
        text: (target) => addTextNode(
          target,
          parentId: parentId,
          depth: childDepth,
        ),
      );
    }
  }

  void _registerEntry(_MutableNodeEntry entry) {
    _nodes[entry.id] = entry;
    _parents[entry.id] = entry.parentId;
    final location = entry.node.location;
    if (location.offset >= 0) {
      final start = location.offset;
      final end = location.length > 0 ? start + location.length : start + 1;
      _locations.add(
        _NodeLocationEntry(
          id: entry.id,
          start: start,
          range: DocumentRange(start: start, end: end),
        ),
      );
    }
  }

  void _appendChild(String parentId, String childId) {
    final parentEntry = _nodes[parentId];
    final childEntry = _nodes[childId];
    if (parentEntry == null || childEntry == null) {
      throw StateError('Parent "$parentId" or child "$childId" missing.');
    }
    final siblings = parentEntry.childIds;
    if (siblings.isNotEmpty) {
      final previousId = siblings.last;
      final previous = _nodes[previousId];
      previous?.nextSiblingId = childId;
      childEntry.previousSiblingId = previousId;
    }
    siblings.add(childId);
  }

  String _nextTextId(String parentId) {
    final next = (_textOrdinals[parentId] ?? 0) + 1;
    _textOrdinals[parentId] = next;
    return '$parentId#text$next';
  }

  String _nextPropertyId(String parentId, String propertyName) {
    final perParent =
        _propertyOrdinals.putIfAbsent(parentId, () => <String, int>{});
    final next = (perParent[propertyName] ?? 0) + 1;
    perParent[propertyName] = next;
    return '$parentId.$propertyName#$next';
  }

  DocumentAst build() {
    final rootId = _rootId;
    if (rootId == null) {
      throw StateError('Document root could not be determined.');
    }
    final immutableNodes = <String, DocumentAstNode>{};
    _nodes.forEach((key, entry) {
      immutableNodes[key] = entry.toNode();
    });
    _locations.sort((a, b) => a.start.compareTo(b.start));
    return DocumentAst._(
      rootId: rootId,
      nodes: immutableNodes,
      parents: _parents,
      outline: _outline,
      locationIndex: _locations,
      nodeIds: _nodeIds,
    );
  }
}

class _MutableNodeEntry {
  _MutableNodeEntry({
    required this.id,
    required this.kind,
    required this.node,
    required this.parentId,
    required this.depth,
  });

  final String id;
  final DocumentNodeKind kind;
  final dart2xaml.XamlNode node;
  final String? parentId;
  final int depth;
  final List<String> childIds = [];
  String? previousSiblingId;
  String? nextSiblingId;

  DocumentAstNode toNode() => DocumentAstNode(
        id: id,
        kind: kind,
        node: node,
        parentId: parentId,
        childIds: List.unmodifiable(childIds),
        previousSiblingId: previousSiblingId,
        nextSiblingId: nextSiblingId,
        depth: depth,
      );
}

class _NodeLocationEntry {
  _NodeLocationEntry({
    required this.id,
    required this.start,
    required this.range,
  });

  final String id;
  final int start;
  final DocumentRange range;
}

class _ChildCandidate implements Comparable<_ChildCandidate> {
  _ChildCandidate.property(
    this.propertyElement, {
    required this.order,
    required this.start,
  })  : element = null,
        text = null;

  _ChildCandidate.node(
    dart2xaml.XamlNode child, {
    required this.order,
    required this.start,
  })  : propertyElement = child is dart2xaml.PropertyElementNode ? child : null,
        element = child is dart2xaml.ElementNode ? child : null,
        text = child is dart2xaml.TextNode ? child : null;

  final dart2xaml.PropertyElementNode? propertyElement;
  final dart2xaml.ElementNode? element;
  final dart2xaml.TextNode? text;
  final int order;
  final int? start;

  @override
  int compareTo(_ChildCandidate other) {
    final startA = start ?? 0x7fffffff;
    final startB = other.start ?? 0x7fffffff;
    final cmp = startA.compareTo(startB);
    if (cmp != 0) {
      return cmp;
    }
    return order.compareTo(other.order);
  }

  void when({
    required void Function(dart2xaml.PropertyElementNode) propertyElement,
    required void Function(dart2xaml.ElementNode) element,
    required void Function(dart2xaml.TextNode) text,
  }) {
    if (this.propertyElement != null) {
      propertyElement(this.propertyElement!);
    } else if (this.element != null) {
      element(this.element!);
    } else if (this.text != null) {
      text(this.text!);
    }
  }
}

int _lowerBound(List<_NodeLocationEntry> entries, int value) {
  var min = 0;
  var max = entries.length;
  while (min < max) {
    final mid = min + ((max - min) >> 1);
    if (entries[mid].start < value) {
      min = mid + 1;
    } else {
      max = mid;
    }
  }
  return min;
}

class _NodeIdAllocator {
  final Set<String> _reserved = {};
  int _counter = 0;

  String elementId(dart2xaml.ElementNode element) {
    final explicit = _extractNodeId(element);
    if (explicit != null && explicit.isNotEmpty) {
      return _reserve(explicit);
    }
    return _reserveGenerated();
  }

  String _reserve(String candidate) {
    var unique = candidate;
    var suffix = 1;
    while (!_reserved.add(unique)) {
      unique = '$candidate#$suffix';
      suffix++;
    }
    return unique;
  }

  String _reserveGenerated() {
    while (true) {
      final candidate = 'node_${++_counter}';
      if (_reserved.add(candidate)) {
        return candidate;
      }
    }
  }
}

int? _locationStart(dart2xaml.XamlLocation location) {
  return location.offset >= 0 ? location.offset : null;
}

String _describeElement(dart2xaml.ElementNode element, String id) {
  final prefix =
      element.namespacePrefix != null && element.namespacePrefix!.isNotEmpty
          ? '${element.namespacePrefix}:'
          : '';
  final baseName = '$prefix${element.name}';
  return id.startsWith('node_') ? baseName : '$baseName ($id)';
}

String _describePropertyElement(dart2xaml.PropertyElementNode element) {
  final prefix = element.namespacePrefix;
  final owner = prefix != null && prefix.isNotEmpty
      ? '${prefix}:${element.ownerName}'
      : element.ownerName;
  return '$owner.${element.name}';
}

String? _extractNodeId(dart2xaml.ElementNode element) {
  for (final directive in element.directives) {
    if (directive.name == 'Name' && directive.value is dart2xaml.LiteralValue) {
      return (directive.value as dart2xaml.LiteralValue).text.trim();
    }
  }
  for (final property in element.properties) {
    if (property.name == 'Name' &&
        property.value is dart2xaml.LiteralValue &&
        (property.ownerNamespacePrefix == 'x' ||
            property.ownerNamespaceUri?.contains('schemas.microsoft.com') ==
                true)) {
      return (property.value as dart2xaml.LiteralValue).text.trim();
    }
  }
  return null;
}
