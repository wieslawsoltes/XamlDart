import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';

import '../document/document_snapshot.dart';
import '../document/document_tree.dart';
import 'document_service.dart';
import 'schema_service.dart';

@immutable
class ValidationDiagnostic {
  const ValidationDiagnostic({
    required this.message,
    required this.nodeId,
    required this.severity,
    this.range,
    this.code,
  });

  final String message;
  final String nodeId;
  final ValidationSeverity severity;
  final DocumentRange? range;
  final String? code;
}

enum ValidationSeverity { info, warning, error }

class ValidationService {
  ValidationService(this._ref);

  final Ref _ref;

  List<ValidationDiagnostic> validate() {
    final snapshot = _ref.read(documentSnapshotProvider);
    final registry = _ref.read(widgetRegistryProvider);
    if (snapshot == null || registry == null) {
      return const [];
    }
    final context = _ValidationContext(
      snapshot: snapshot,
      registry: registry,
    );
    return context.validate();
  }
}

final validationServiceProvider = Provider<ValidationService>(
  ValidationService.new,
);

class _ValidationContext {
  _ValidationContext({
    required this.snapshot,
    required this.registry,
  });

  final DocumentSnapshot snapshot;
  final dart2xaml.WidgetRegistry registry;
  final List<ValidationDiagnostic> _diagnostics = [];

  List<ValidationDiagnostic> validate() {
    for (final entry in snapshot.ast.nodes) {
      if (entry.kind == DocumentNodeKind.element) {
        _validateElement(entry);
      } else if (entry.kind == DocumentNodeKind.propertyElement) {
        _validatePropertyElement(entry);
      }
    }
    return List.unmodifiable(_diagnostics);
  }

  void _validateElement(DocumentAstNode entry) {
    final element = entry.element;
    if (element == null) {
      return;
    }
    final metadata = _lookupElementMetadata(element);
    if (metadata == null) {
      _addDiag(
        message:
            'Unknown element ${element.namespacePrefix ?? ''}${element.name}',
        nodeId: entry.id,
        severity: ValidationSeverity.error,
      );
      return;
    }
    if (!metadata.canAcceptChildren) {
      final hasElementChildren =
          element.children.any((child) => child is dart2xaml.ElementNode);
      if (hasElementChildren) {
        _addDiag(
          message:
              '${metadata.tagName} cannot contain direct element children.',
          nodeId: entry.id,
          severity: ValidationSeverity.error,
        );
      }
    }

    _validateRequiredProperties(entry.id, element, metadata);

    for (final property in element.properties) {
      final propertyMetadata = _resolvePropertyMetadata(
        element: element,
        elementMetadata: metadata,
        propertyName: property.name,
        ownerName: property.ownerName,
        ownerNamespaceUri: property.ownerNamespaceUri,
      );
      if (propertyMetadata == null) {
        _addDiag(
          message: 'Unknown property ${property.name} on ${metadata.tagName}.',
          nodeId: '${entry.id}.${property.name}',
          severity: ValidationSeverity.error,
        );
        continue;
      }
      if (!propertyMetadata.supportsBinding &&
          property.value is dart2xaml.BindingValue) {
        _addDiag(
          message:
              'Property ${property.name} does not support bindings on ${metadata.tagName}.',
          nodeId: '${entry.id}.${property.name}',
          severity: ValidationSeverity.error,
        );
      }
    }
  }

  void _validatePropertyElement(DocumentAstNode entry) {
    final propertyElement = entry.propertyElement;
    if (propertyElement == null) {
      return;
    }
    final parentId = entry.parentId;
    if (parentId == null) {
      return;
    }
    final parent = snapshot.ast.nodeById(parentId);
    final parentElement = parent?.element;
    if (parentElement == null) {
      return;
    }
    final parentMetadata = _lookupElementMetadata(parentElement);
    if (parentMetadata == null) {
      return;
    }
    final propertyMetadata = _resolvePropertyMetadata(
      element: parentElement,
      elementMetadata: parentMetadata,
      propertyName: propertyElement.name,
      ownerName: propertyElement.ownerName,
      ownerNamespaceUri: propertyElement.namespaceUri,
    );
    if (propertyMetadata == null) {
      _addDiag(
        message:
            'Unknown property ${propertyElement.ownerName}.${propertyElement.name} on ${parentMetadata.tagName}.',
        nodeId: entry.id,
        severity: ValidationSeverity.error,
      );
      return;
    }
    if (!propertyMetadata.isChildProperty) {
      _addDiag(
        message:
            'Property ${propertyElement.name} on ${parentMetadata.tagName} cannot be used as a property element.',
        nodeId: entry.id,
        severity: ValidationSeverity.error,
      );
    }
  }

  void _validateRequiredProperties(
    String nodeId,
    dart2xaml.ElementNode element,
    dart2xaml.WidgetMetadata metadata,
  ) {
    for (final entry in metadata.properties.entries) {
      final propertyMetadata = entry.value;
      if (!propertyMetadata.required) {
        continue;
      }
      final hasAttribute = element.properties.any((property) {
        final ownerMatches = property.ownerName == null ||
            property.ownerName!.isEmpty ||
            property.ownerName == metadata.tagName;
        return ownerMatches && property.name == propertyMetadata.name;
      });
      final hasPropertyElement = element.propertyElements.any((propElement) {
        if (propElement.name != propertyMetadata.name) {
          return false;
        }
        if (propElement.ownerName != null &&
            propElement.ownerName!.isNotEmpty &&
            propElement.ownerName != metadata.tagName) {
          return false;
        }
        return true;
      });
      if (!hasAttribute && !hasPropertyElement) {
        _addDiag(
          message:
              'Property ${propertyMetadata.name} is required for ${metadata.tagName}.',
          nodeId: nodeId,
          severity: ValidationSeverity.error,
        );
      }
    }
  }

  dart2xaml.WidgetMetadata? _lookupElementMetadata(
    dart2xaml.ElementNode element,
  ) {
    final namespaceUri = element.namespaceUri;
    if (!_namespaceKnown(namespaceUri)) {
      return null;
    }
    return registry.lookup(namespaceUri, element.name);
  }

  dart2xaml.PropertyMetadata? _resolvePropertyMetadata({
    required dart2xaml.ElementNode element,
    required dart2xaml.WidgetMetadata elementMetadata,
    required String propertyName,
    String? ownerName,
    String? ownerNamespaceUri,
  }) {
    dart2xaml.WidgetMetadata? targetMetadata;
    if (ownerName == null ||
        ownerName.isEmpty ||
        ownerName == elementMetadata.tagName) {
      targetMetadata = elementMetadata;
    } else if (ownerNamespaceUri != null &&
        _namespaceKnown(ownerNamespaceUri)) {
      targetMetadata = registry.lookup(ownerNamespaceUri, ownerName);
    }
    if (targetMetadata == null) {
      return null;
    }
    final property = targetMetadata.properties[propertyName];
    if (property != null) {
      return property;
    }
    return targetMetadata.attachedProperties[propertyName];
  }

  bool _namespaceKnown(String? uri) {
    if (uri == null || uri.isEmpty) {
      return false;
    }
    return registry.namespaces.any((ns) => ns.uri == uri);
  }

  void _addDiag({
    required String message,
    required String nodeId,
    required ValidationSeverity severity,
    DocumentRange? range,
    String? code,
  }) {
    final diagnosticRange = range ?? _rangeForNode(nodeId);
    _diagnostics.add(
      ValidationDiagnostic(
        message: message,
        nodeId: nodeId,
        severity: severity,
        range: diagnosticRange,
        code: code,
      ),
    );
  }

  DocumentRange? _rangeForNode(String nodeId) {
    final node = snapshot.ast.nodeById(nodeId);
    final location = node?.node.location;
    if (location == null || location == dart2xaml.XamlLocation.unknown) {
      return null;
    }
    return DocumentRange(
      start: location.offset,
      end: location.offset + location.length,
    );
  }
}
