/// Models widget/namespace metadata consumed by the generator and runtime.
library;

import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

/// Describes how a XAML tag maps to a Dart type.
@immutable
class WidgetMetadata {
  const WidgetMetadata({
    required this.tagName,
    required this.dartClass,
    required this.importUri,
    this.constFriendly = false,
    this.canAcceptChildren = true,
    this.properties = const {},
    this.attachedProperties = const {},
  });

  final String tagName;
  final String dartClass;
  final String importUri;
  final bool constFriendly;
  final bool canAcceptChildren;
  final Map<String, PropertyMetadata> properties;
  final Map<String, PropertyMetadata> attachedProperties;

  WidgetMetadata copyWith({
    String? tagName,
    String? dartClass,
    String? importUri,
    bool? constFriendly,
    bool? canAcceptChildren,
    Map<String, PropertyMetadata>? properties,
    Map<String, PropertyMetadata>? attachedProperties,
  }) {
    return WidgetMetadata(
      tagName: tagName ?? this.tagName,
      dartClass: dartClass ?? this.dartClass,
      importUri: importUri ?? this.importUri,
      constFriendly: constFriendly ?? this.constFriendly,
      canAcceptChildren: canAcceptChildren ?? this.canAcceptChildren,
      properties: properties ?? this.properties,
      attachedProperties: attachedProperties ?? this.attachedProperties,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'tag': tagName,
      'class': dartClass,
      'import': importUri,
      'constFriendly': constFriendly,
      'canAcceptChildren': canAcceptChildren,
      'properties': properties.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'attachedProperties': attachedProperties.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
    };
  }

  static WidgetMetadata fromJson(Map<String, Object?> json) {
    final propsJson = json['properties'] as Map<String, Object?>? ?? {};
    final props = <String, PropertyMetadata>{};
    propsJson.forEach((key, value) {
      if (value is Map<String, Object?>) {
        props[key] = PropertyMetadata.fromJson(value);
      }
    });
    final attachedPropsJson =
        json['attachedProperties'] as Map<String, Object?>? ?? {};
    final attachedProps = <String, PropertyMetadata>{};
    attachedPropsJson.forEach((key, value) {
      if (value is Map<String, Object?>) {
        attachedProps[key] = PropertyMetadata.fromJson(value);
      }
    });
    return WidgetMetadata(
      tagName: json['tag'] as String,
      dartClass: json['class'] as String,
      importUri: json['import'] as String,
      constFriendly: json['constFriendly'] as bool? ?? false,
      canAcceptChildren: json['canAcceptChildren'] as bool? ?? true,
      properties: props,
      attachedProperties: attachedProps,
    );
  }
}

/// Describes a tag attribute/property.
@immutable
class PropertyMetadata {
  const PropertyMetadata({
    required this.name,
    required this.type,
    this.required = false,
    this.isList = false,
    this.isChildProperty = false,
    this.supportsBinding = true,
    this.supportsExpression = true,
    this.positionalIndex,
    this.attachedWrapperClass,
    this.attachedWrapperImport,
    this.attachedChildParameter,
    this.attachedValueParameter,
    this.defaultValue,
    this.enumValues = const [],
  });

  final String name;
  final String type;
  final bool required;
  final bool isList;
  final bool isChildProperty;
  final bool supportsBinding;
  final bool supportsExpression;
  final int? positionalIndex;
  final String? attachedWrapperClass;
  final String? attachedWrapperImport;
  final String? attachedChildParameter;
  final String? attachedValueParameter;
  final String? defaultValue;
  final List<String> enumValues;

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'type': type,
        'required': required,
        'isList': isList,
        'isChildProperty': isChildProperty,
        'supportsBinding': supportsBinding,
        'supportsExpression': supportsExpression,
        'positionalIndex': positionalIndex,
        'attachedWrapperClass': attachedWrapperClass,
        'attachedWrapperImport': attachedWrapperImport,
        'attachedChildParameter': attachedChildParameter,
        'attachedValueParameter': attachedValueParameter,
        'defaultValue': defaultValue,
        'enumValues': enumValues,
      };

  static PropertyMetadata fromJson(Map<String, Object?> json) {
    return PropertyMetadata(
      name: json['name'] as String,
      type: json['type'] as String,
      required: json['required'] as bool? ?? false,
      isList: json['isList'] as bool? ?? false,
      isChildProperty: json['isChildProperty'] as bool? ?? false,
      supportsBinding: json['supportsBinding'] as bool? ?? true,
      supportsExpression: json['supportsExpression'] as bool? ?? true,
      positionalIndex: json['positionalIndex'] as int?,
      attachedWrapperClass: json['attachedWrapperClass'] as String?,
      attachedWrapperImport: json['attachedWrapperImport'] as String?,
      attachedChildParameter: json['attachedChildParameter'] as String?,
      attachedValueParameter: json['attachedValueParameter'] as String?,
      defaultValue: json['defaultValue'] as String?,
      enumValues: (json['enumValues'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const [],
    );
  }
}

@immutable
class WidgetNamespace {
  const WidgetNamespace({
    required this.prefix,
    required this.uri,
    required this.importUri,
  });

  final String prefix;
  final String uri;
  final String importUri;
}

class WidgetRegistryEntry {
  const WidgetRegistryEntry({
    required this.namespaceUri,
    required this.metadata,
  });

  final String namespaceUri;
  final WidgetMetadata metadata;
}

/// Aggregates all registered widgets and namespaces.
class WidgetRegistry {
  WidgetRegistry(
    Map<String, WidgetMetadata> widgets, {
    String defaultNamespaceUri = 'urn:flutter',
    List<WidgetNamespace> namespaces = const [],
  }) : this._(
          widgetsByNamespace: {
            defaultNamespaceUri: Map<String, WidgetMetadata>.unmodifiable(widgets),
          },
          namespaces: namespaces.isEmpty
              ? [
                  WidgetNamespace(
                    prefix: '',
                    uri: defaultNamespaceUri,
                    importUri: '',
                  ),
                ]
              : namespaces,
          defaultNamespaceUri: defaultNamespaceUri,
        );

  WidgetRegistry._({
    required Map<String, Map<String, WidgetMetadata>> widgetsByNamespace,
    required List<WidgetNamespace> namespaces,
    String? defaultNamespaceUri,
  }) : this._internal(
          normalizedNamespaces: _normalizeNamespaces(widgetsByNamespace),
          namespaces: namespaces,
          defaultNamespaceUri: defaultNamespaceUri,
        );

  WidgetRegistry._internal({
    required Map<String, Map<String, WidgetMetadata>> normalizedNamespaces,
    required List<WidgetNamespace> namespaces,
    String? defaultNamespaceUri,
  })  : _widgetsByNamespace = normalizedNamespaces,
        namespaces = List<WidgetNamespace>.unmodifiable(namespaces),
        _defaultNamespaceUri = defaultNamespaceUri ??
            (namespaces.isNotEmpty ? namespaces.first.uri : ''),
        widgets = Map<String, WidgetMetadata>.unmodifiable(
          _flattenWidgets(normalizedNamespaces),
        );

  factory WidgetRegistry.fromJson(String jsonSource, {Uri? relativeTo}) {
    final decoded = json.decode(jsonSource) as Map<String, Object?>;
    final namespaceNodes = decoded['namespaces'] as List<Object?>? ?? const [];
    final namespaces = <WidgetNamespace>[
      for (final raw in namespaceNodes)
        if (raw is Map<String, Object?>)
          WidgetNamespace(
            prefix: (raw['prefix'] as String? ?? '').trim(),
            uri: (raw['uri'] as String? ?? '').trim(),
            importUri: _resolveNamespaceImport(
              raw['package'] as String? ?? '',
              relativeTo,
            ),
          ),
    ];
    final defaultNamespace = _selectDefaultNamespace(namespaces);
    final defaultNamespaceUri = defaultNamespace?.uri ?? '';

    final widgetsJson = decoded['widgets'] as List<Object?>? ?? const [];
    final widgetsByNamespace = <String, Map<String, WidgetMetadata>>{};
    for (final raw in widgetsJson) {
      if (raw is! Map<String, Object?>) {
        continue;
      }
      final metadata = WidgetMetadata.fromJson(raw);
      final namespaceId = raw['namespace'] as String?;
      final namespaceUri = _resolveWidgetNamespace(
        namespaceId,
        namespaces,
        defaultNamespaceUri,
      );
      final namespaceWidgets = widgetsByNamespace.putIfAbsent(
        namespaceUri,
        () => <String, WidgetMetadata>{},
      );
      namespaceWidgets[metadata.tagName] = metadata;
    }

    return WidgetRegistry._(
      widgetsByNamespace: widgetsByNamespace,
      namespaces: namespaces,
      defaultNamespaceUri: defaultNamespaceUri,
    );
  }

  final Map<String, WidgetMetadata> widgets;
  final List<WidgetNamespace> namespaces;
  final Map<String, Map<String, WidgetMetadata>> _widgetsByNamespace;
  final String? _defaultNamespaceUri;

  Iterable<WidgetRegistryEntry> get entries sync* {
    for (final namespace in _widgetsByNamespace.entries) {
      for (final widget in namespace.value.entries) {
        yield WidgetRegistryEntry(
          namespaceUri: namespace.key,
          metadata: widget.value,
        );
      }
    }
  }

  WidgetMetadata? operator [](String tagName) {
    if (_defaultNamespaceUri == null || _defaultNamespaceUri!.isEmpty) {
      return null;
    }
    return lookup(_defaultNamespaceUri!, tagName);
  }

  WidgetMetadata? lookup(String namespaceUri, String tagName) {
    final namespaceWidgets = _widgetsByNamespace[namespaceUri];
    return namespaceWidgets?[tagName];
  }

  bool containsTag(String tagName, {String? namespaceUri}) {
    if (namespaceUri != null) {
      return _widgetsByNamespace[namespaceUri]?.containsKey(tagName) ?? false;
    }
    if (_defaultNamespaceUri == null) {
      return false;
    }
    return _widgetsByNamespace[_defaultNamespaceUri!]?.containsKey(tagName) ??
        false;
  }

  WidgetRegistry merge(WidgetRegistry other) {
    final mergedNamespaces = <WidgetNamespace>[
      ...namespaces,
      for (final ns in other.namespaces)
        if (!_containsNamespace(namespaces, ns.uri)) ns,
    ];
    final mergedWidgets = <String, Map<String, WidgetMetadata>>{};
    void mergeSource(Map<String, Map<String, WidgetMetadata>> source) {
      source.forEach((namespaceUri, widgetMap) {
        final target = mergedWidgets.putIfAbsent(
          namespaceUri,
          () => <String, WidgetMetadata>{},
        );
        target.addAll(widgetMap);
      });
    }

    mergeSource(_widgetsByNamespace);
    mergeSource(other._widgetsByNamespace);

    return WidgetRegistry._(
      widgetsByNamespace: mergedWidgets,
      namespaces: mergedNamespaces,
      defaultNamespaceUri: _defaultNamespaceUri ?? other._defaultNamespaceUri,
    );
  }

  String describe() {
    final buffer = StringBuffer();
    for (final entry in entries) {
      final prefix = entry.namespaceUri.isEmpty ? '(default)' : entry.namespaceUri;
      buffer.writeln(
        '$prefix:${entry.metadata.tagName} -> '
        '${entry.metadata.dartClass} (${entry.metadata.importUri})',
      );
    }
    return buffer.toString();
  }

  /// Resolves an import URI relative to another file, convenience for CLI usage.
  static String resolveImport(String importPath, Uri baseUri) {
    if (importPath.startsWith('package:') || importPath.startsWith('dart:')) {
      return importPath;
    }
    final resolved = baseUri.resolve(importPath);
    return p.normalize(resolved.toFilePath());
  }

  static String qualifiedName(String namespaceUri, String tagName) {
    return '$namespaceUri::$tagName';
  }

  static Map<String, WidgetMetadata> _flattenWidgets(
    Map<String, Map<String, WidgetMetadata>> source,
  ) {
    final flattened = <String, WidgetMetadata>{};
    source.forEach((namespaceUri, widgets) {
      widgets.forEach((tag, metadata) {
        flattened[qualifiedName(namespaceUri, tag)] = metadata;
      });
    });
    return flattened;
  }

  static Map<String, Map<String, WidgetMetadata>> _normalizeNamespaces(
    Map<String, Map<String, WidgetMetadata>> input,
  ) {
    final normalized = <String, Map<String, WidgetMetadata>>{};
    input.forEach((namespaceUri, widgets) {
      normalized[namespaceUri] =
          Map<String, WidgetMetadata>.unmodifiable(Map.of(widgets));
    });
    return Map<String, Map<String, WidgetMetadata>>.unmodifiable(normalized);
  }

  static String _resolveWidgetNamespace(
    String? namespaceId,
    List<WidgetNamespace> namespaces,
    String fallback,
  ) {
    final trimmed = namespaceId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return fallback;
    }
    final byUri = _findNamespaceByUri(namespaces, trimmed);
    if (byUri != null) {
      return byUri.uri;
    }
    final byPrefix = _findNamespaceByPrefix(namespaces, trimmed);
    if (byPrefix != null) {
      return byPrefix.uri;
    }
    return trimmed;
  }

  static String _resolveNamespaceImport(String package, Uri? relativeTo) {
    final trimmed = package.trim();
    if (trimmed.isEmpty || relativeTo == null) {
      return trimmed;
    }
    return resolveImport(trimmed, relativeTo);
  }

  static bool _containsNamespace(
    List<WidgetNamespace> namespaces,
    String uri,
  ) {
    return _findNamespaceByUri(namespaces, uri) != null;
  }

  static WidgetNamespace? _findNamespaceByUri(
    List<WidgetNamespace> namespaces,
    String uri,
  ) {
    for (final namespace in namespaces) {
      if (namespace.uri == uri) {
        return namespace;
      }
    }
    return null;
  }

  static WidgetNamespace? _findNamespaceByPrefix(
    List<WidgetNamespace> namespaces,
    String prefix,
  ) {
    for (final namespace in namespaces) {
      if (namespace.prefix == prefix) {
        return namespace;
      }
    }
    return null;
  }

  static WidgetNamespace? _selectDefaultNamespace(
    List<WidgetNamespace> namespaces,
  ) {
    for (final namespace in namespaces) {
      if (namespace.prefix.isEmpty) {
        return namespace;
      }
    }
    return namespaces.isNotEmpty ? namespaces.first : null;
  }
}
