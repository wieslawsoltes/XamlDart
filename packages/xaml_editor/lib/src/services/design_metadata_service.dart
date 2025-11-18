import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';

import '../document/document_snapshot.dart';
import 'document_service.dart';
import 'selection_service.dart';
import 'schema_service.dart';

@immutable
class DesignNodeMetadata {
  const DesignNodeMetadata({
    required this.nodeId,
    required this.tagName,
    required this.namespaceUri,
    required this.dartClass,
    required this.importUri,
    required this.canAcceptChildren,
    required this.properties,
  });

  final String nodeId;
  final String tagName;
  final String namespaceUri;
  final String dartClass;
  final String importUri;
  final bool canAcceptChildren;
  final List<DesignPropertyDescriptor> properties;
}

@immutable
class DesignPropertyDescriptor {
  const DesignPropertyDescriptor({
    required this.name,
    required this.type,
    required this.isRequired,
    required this.isChildProperty,
    required this.supportsBinding,
    required this.supportsExpression,
    this.defaultValue,
    this.enumValues = const [],
  });

  final String name;
  final String type;
  final bool isRequired;
  final bool isChildProperty;
  final bool supportsBinding;
  final bool supportsExpression;
  final String? defaultValue;
  final List<String> enumValues;
}

class DesignMetadataService {
  DesignMetadataService(this._ref);

  final Ref _ref;

  DesignNodeMetadata? metadataForNode(String nodeId) {
    final snapshot = _ref.read(documentSnapshotProvider);
    final registry = _ref.read(widgetRegistryProvider);
    if (snapshot == null || registry == null) {
      return null;
    }
    final node = snapshot.ast.nodeById(nodeId);
    final element = node?.element;
    if (node == null || element == null) {
      return null;
    }
    final widgetMetadata = registry.lookup(element.namespaceUri, element.name);
    if (widgetMetadata == null) {
      return null;
    }
    final descriptors = <DesignPropertyDescriptor>[
      ..._descriptorsFromMap(widgetMetadata.properties),
      ..._descriptorsFromMap(widgetMetadata.attachedProperties),
    ]..sort((a, b) => a.name.compareTo(b.name));
    return DesignNodeMetadata(
      nodeId: nodeId,
      tagName: widgetMetadata.tagName,
      namespaceUri: element.namespaceUri,
      dartClass: widgetMetadata.dartClass,
      importUri: widgetMetadata.importUri,
      canAcceptChildren: widgetMetadata.canAcceptChildren,
      properties: descriptors,
    );
  }

  Iterable<DesignPropertyDescriptor> _descriptorsFromMap(
    Map<String, dart2xaml.PropertyMetadata> source,
  ) sync* {
    for (final entry in source.entries) {
      final metadata = entry.value;
      yield DesignPropertyDescriptor(
        name: metadata.name,
        type: metadata.type,
        isRequired: metadata.required,
        isChildProperty: metadata.isChildProperty,
        supportsBinding: metadata.supportsBinding,
        supportsExpression: metadata.supportsExpression,
        defaultValue: metadata.defaultValue,
        enumValues: metadata.enumValues,
      );
    }
  }
}

final designMetadataServiceProvider = Provider<DesignMetadataService>(
  (ref) => DesignMetadataService(ref),
);

final selectedNodeMetadataProvider = Provider<DesignNodeMetadata?>(
  (ref) {
    final selection = ref.watch(selectionServiceProvider);
    if (!selection.hasSelection || selection.primaryId == null) {
      return null;
    }
    return ref
        .watch(designMetadataServiceProvider)
        .metadataForNode(selection.primaryId!);
  },
);
