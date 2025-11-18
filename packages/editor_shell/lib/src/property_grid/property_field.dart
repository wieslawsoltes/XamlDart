import 'package:flutter/material.dart';
import 'package:xaml_editor/xaml_editor.dart';

enum PropertySection {
  layout,
  appearance,
  data,
  behaviors,
  accessibility,
  directives,
}

extension PropertySectionMetadata on PropertySection {
  String get label {
    switch (this) {
      case PropertySection.layout:
        return 'Layout';
      case PropertySection.appearance:
        return 'Appearance';
      case PropertySection.data:
        return 'Data';
      case PropertySection.behaviors:
        return 'Behaviors';
      case PropertySection.accessibility:
        return 'Accessibility';
      case PropertySection.directives:
        return 'Directives';
    }
  }

  IconData get icon {
    switch (this) {
      case PropertySection.layout:
        return Icons.grid_on;
      case PropertySection.appearance:
        return Icons.brush_outlined;
      case PropertySection.data:
        return Icons.storage;
      case PropertySection.behaviors:
        return Icons.flash_on;
      case PropertySection.accessibility:
        return Icons.accessibility_new;
      case PropertySection.directives:
        return Icons.code;
    }
  }
}

enum PropertyEditorKind {
  text,
  number,
  enumValue,
  color,
  binding,
}

class PropertyFieldModel {
  PropertyFieldModel({
    required this.id,
    required this.displayName,
    required this.section,
    required this.editorKind,
    required this.originalValue,
    this.enumOptions = const <String>[],
    this.isDirective = false,
  });

  final String id;
  final String displayName;
  final PropertySection section;
  final PropertyEditorKind editorKind;
  final String originalValue;
  final List<String> enumOptions;
  final bool isDirective;

  bool get hasEnumeratedOptions =>
      editorKind == PropertyEditorKind.enumValue && enumOptions.isNotEmpty;

  bool get isBinding =>
      editorKind == PropertyEditorKind.binding ||
      originalValue.trim().startsWith('{Binding');
}

List<PropertyFieldModel> buildPropertyFields(NodeInspection inspection) {
  final fields = <PropertyFieldModel>[];
  for (final entry in inspection.properties.entries) {
    fields.add(
      _descriptorFor(entry.key, entry.value, isDirective: false),
    );
  }
  for (final entry in inspection.directives.entries) {
    fields.add(
      _descriptorFor(entry.key, entry.value, isDirective: true),
    );
  }
  fields.sort(
    (a, b) => a.section == b.section
        ? a.displayName.compareTo(b.displayName)
        : a.section.index.compareTo(b.section.index),
  );
  return fields;
}

PropertyFieldModel _descriptorFor(
  String name,
  String value, {
  required bool isDirective,
}) {
  final normalizedName = name.trim();
  final section = isDirective
      ? PropertySection.directives
      : _sectionOverrides[normalizedName] ??
          _sectionHeuristics(normalizedName, value);
  final editorKind = _editorOverrides[normalizedName] ??
      _editorHeuristics(normalizedName, value);
  final enumOptions = _enumOptions[normalizedName] ?? const <String>[];
  return PropertyFieldModel(
    id: normalizedName,
    displayName: normalizedName,
    section: section,
    editorKind: editorKind,
    originalValue: value,
    enumOptions: enumOptions,
    isDirective: isDirective,
  );
}

PropertySection _sectionHeuristics(String name, String value) {
  final lower = name.toLowerCase();
  if (lower.contains('width') ||
      lower.contains('height') ||
      lower.contains('margin') ||
      lower.contains('padding') ||
      lower.contains('spacing')) {
    return PropertySection.layout;
  }
  if (lower.contains('command') ||
      lower.contains('enabled') ||
      lower.contains('gesture')) {
    return PropertySection.behaviors;
  }
  if (lower.contains('automation') || lower.contains('accessibility')) {
    return PropertySection.accessibility;
  }
  if (lower.contains('text') ||
      lower.contains('content') ||
      lower.contains('binding') ||
      value.trim().startsWith('{Binding')) {
    return PropertySection.data;
  }
  if (lower.contains('color') ||
      lower.contains('font') ||
      lower.contains('style')) {
    return PropertySection.appearance;
  }
  return PropertySection.appearance;
}

PropertyEditorKind _editorHeuristics(String name, String value) {
  final trimmed = value.trim();
  if (trimmed.startsWith('{Binding')) {
    return PropertyEditorKind.binding;
  }
  if (_enumOptions.containsKey(name)) {
    return PropertyEditorKind.enumValue;
  }
  if (_colorPattern.hasMatch(trimmed) || name.toLowerCase().contains('color')) {
    return PropertyEditorKind.color;
  }
  final numeric = double.tryParse(trimmed);
  if (numeric != null ||
      name.toLowerCase().contains('width') ||
      name.toLowerCase().contains('height') ||
      name.toLowerCase().contains('spacing') ||
      name.toLowerCase().contains('size')) {
    return PropertyEditorKind.number;
  }
  return PropertyEditorKind.text;
}

final Map<String, PropertySection> _sectionOverrides =
    <String, PropertySection>{
  'Command': PropertySection.behaviors,
  'IsEnabled': PropertySection.behaviors,
  'Orientation': PropertySection.layout,
  'Spacing': PropertySection.layout,
  'HorizontalAlignment': PropertySection.layout,
  'VerticalAlignment': PropertySection.layout,
  'Text': PropertySection.data,
  'Content': PropertySection.data,
  'Foreground': PropertySection.appearance,
  'Background': PropertySection.appearance,
  'AutomationProperties.Name': PropertySection.accessibility,
};

final Map<String, PropertyEditorKind> _editorOverrides =
    <String, PropertyEditorKind>{
  'Orientation': PropertyEditorKind.enumValue,
  'HorizontalAlignment': PropertyEditorKind.enumValue,
  'VerticalAlignment': PropertyEditorKind.enumValue,
  'Command': PropertyEditorKind.binding,
  'Content': PropertyEditorKind.text,
};

final Map<String, List<String>> _enumOptions = <String, List<String>>{
  'Orientation': <String>['Horizontal', 'Vertical'],
  'HorizontalAlignment': <String>['Left', 'Center', 'Right', 'Stretch'],
  'VerticalAlignment': <String>['Top', 'Center', 'Bottom', 'Stretch'],
};

final RegExp _colorPattern = RegExp(r'^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');
