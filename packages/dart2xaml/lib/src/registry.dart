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
  });

  final String tagName;
  final String dartClass;
  final String importUri;
  final bool constFriendly;
  final bool canAcceptChildren;
  final Map<String, PropertyMetadata> properties;

  WidgetMetadata copyWith({
    String? tagName,
    String? dartClass,
    String? importUri,
    bool? constFriendly,
    bool? canAcceptChildren,
    Map<String, PropertyMetadata>? properties,
  }) {
    return WidgetMetadata(
      tagName: tagName ?? this.tagName,
      dartClass: dartClass ?? this.dartClass,
      importUri: importUri ?? this.importUri,
      constFriendly: constFriendly ?? this.constFriendly,
      canAcceptChildren: canAcceptChildren ?? this.canAcceptChildren,
      properties: properties ?? this.properties,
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
    return WidgetMetadata(
      tagName: json['tag'] as String,
      dartClass: json['class'] as String,
      importUri: json['import'] as String,
      constFriendly: json['constFriendly'] as bool? ?? false,
      canAcceptChildren: json['canAcceptChildren'] as bool? ?? true,
      properties: props,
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
  });

  final String name;
  final String type;
  final bool required;
  final bool isList;
  final bool isChildProperty;
  final bool supportsBinding;
  final bool supportsExpression;
  final int? positionalIndex;

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'type': type,
        'required': required,
        'isList': isList,
        'isChildProperty': isChildProperty,
        'supportsBinding': supportsBinding,
        'supportsExpression': supportsExpression,
        'positionalIndex': positionalIndex,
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
    );
  }
}

/// Aggregates all registered widgets and namespaces.
class WidgetRegistry {
  WidgetRegistry(this.widgets);

  factory WidgetRegistry.fromJson(String jsonSource, {Uri? relativeTo}) {
    final decoded = json.decode(jsonSource) as Map<String, Object?>;
    final widgetsJson = decoded['widgets'] as List<Object?>? ?? [];
    final widgets = <String, WidgetMetadata>{};
    for (final raw in widgetsJson) {
      if (raw is Map<String, Object?>) {
        final metadata = WidgetMetadata.fromJson(raw);
        widgets[metadata.tagName] = metadata;
      }
    }
    return WidgetRegistry(widgets);
  }

  final Map<String, WidgetMetadata> widgets;

  WidgetMetadata? operator [](String tagName) => widgets[tagName];

  bool containsTag(String tagName) => widgets.containsKey(tagName);

  WidgetRegistry merge(WidgetRegistry other) {
    final merged = Map<String, WidgetMetadata>.from(widgets);
    merged.addAll(other.widgets);
    return WidgetRegistry(merged);
  }

  String describe() {
    final buffer = StringBuffer();
    widgets.forEach((tag, metadata) {
      buffer.writeln('$tag -> ${metadata.dartClass} (${metadata.importUri})');
    });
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
}
