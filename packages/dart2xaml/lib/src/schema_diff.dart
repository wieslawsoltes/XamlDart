import 'registry.dart';

class WidgetRegistryDiff {
  WidgetRegistryDiff({
    this.added = const [],
    this.removed = const [],
    this.changed = const [],
  });

  final List<WidgetDiff> added;
  final List<WidgetDiff> removed;
  final List<WidgetChange> changed;

  bool get isEmpty => added.isEmpty && removed.isEmpty && changed.isEmpty;
}

class WidgetDiff {
  WidgetDiff({
    required this.namespaceUri,
    required this.metadata,
  });

  final String namespaceUri;
  final WidgetMetadata metadata;

  String get qualifiedName =>
      WidgetRegistry.qualifiedName(namespaceUri, metadata.tagName);
}

class WidgetChange {
  WidgetChange({
    required this.namespaceUri,
    required this.oldMetadata,
    required this.newMetadata,
    this.propertyDiff = const PropertyDiff(),
  });

  final String namespaceUri;
  final WidgetMetadata oldMetadata;
  final WidgetMetadata newMetadata;
  final PropertyDiff propertyDiff;
}

class PropertyDiff {
  const PropertyDiff({
    this.added = const [],
    this.removed = const [],
    this.changed = const [],
  });

  final List<PropertyMetadata> added;
  final List<PropertyMetadata> removed;
  final List<PropertyChange> changed;

  bool get isEmpty => added.isEmpty && removed.isEmpty && changed.isEmpty;
}

class PropertyChange {
  PropertyChange({
    required this.name,
    required this.oldMetadata,
    required this.newMetadata,
  });

  final String name;
  final PropertyMetadata oldMetadata;
  final PropertyMetadata newMetadata;
}

WidgetRegistryDiff diffWidgetRegistries(
  WidgetRegistry oldRegistry,
  WidgetRegistry newRegistry,
) {
  final added = <WidgetDiff>[];
  final removed = <WidgetDiff>[];
  final changed = <WidgetChange>[];

  final oldEntries = {
    for (final entry in oldRegistry.entries)
      WidgetRegistry.qualifiedName(entry.namespaceUri, entry.metadata.tagName):
          entry,
  };
  final newEntries = {
    for (final entry in newRegistry.entries)
      WidgetRegistry.qualifiedName(entry.namespaceUri, entry.metadata.tagName):
          entry,
  };

  for (final key in newEntries.keys) {
    if (!oldEntries.containsKey(key)) {
      final entry = newEntries[key]!;
      added.add(WidgetDiff(
          namespaceUri: entry.namespaceUri, metadata: entry.metadata));
    }
  }

  for (final key in oldEntries.keys) {
    if (!newEntries.containsKey(key)) {
      final entry = oldEntries[key]!;
      removed.add(WidgetDiff(
          namespaceUri: entry.namespaceUri, metadata: entry.metadata));
    }
  }

  for (final key in newEntries.keys) {
    if (!oldEntries.containsKey(key)) {
      continue;
    }
    final oldEntry = oldEntries[key]!;
    final newEntry = newEntries[key]!;
    final propertyDiff = _diffProperties(oldEntry.metadata, newEntry.metadata);
    final widgetChanged = propertyDiff.isEmpty
        ? !_metadataEquals(oldEntry.metadata, newEntry.metadata)
        : true;
    if (widgetChanged) {
      changed.add(
        WidgetChange(
          namespaceUri: newEntry.namespaceUri,
          oldMetadata: oldEntry.metadata,
          newMetadata: newEntry.metadata,
          propertyDiff: propertyDiff,
        ),
      );
    }
  }

  return WidgetRegistryDiff(added: added, removed: removed, changed: changed);
}

PropertyDiff _diffProperties(
  WidgetMetadata oldMetadata,
  WidgetMetadata newMetadata,
) {
  final added = <PropertyMetadata>[];
  final removed = <PropertyMetadata>[];
  final changed = <PropertyChange>[];

  void compareMaps(
    Map<String, PropertyMetadata> oldMap,
    Map<String, PropertyMetadata> newMap,
  ) {
    for (final key in newMap.keys) {
      if (!oldMap.containsKey(key)) {
        added.add(newMap[key]!);
        continue;
      }
      final oldProp = oldMap[key]!;
      final newProp = newMap[key]!;
      if (!_propertyEquals(oldProp, newProp)) {
        changed.add(PropertyChange(
            name: key, oldMetadata: oldProp, newMetadata: newProp));
      }
    }
    for (final key in oldMap.keys) {
      if (!newMap.containsKey(key)) {
        removed.add(oldMap[key]!);
      }
    }
  }

  compareMaps(oldMetadata.properties, newMetadata.properties);
  compareMaps(oldMetadata.attachedProperties, newMetadata.attachedProperties);

  return PropertyDiff(added: added, removed: removed, changed: changed);
}

bool _metadataEquals(WidgetMetadata a, WidgetMetadata b) {
  return a.tagName == b.tagName &&
      a.dartClass == b.dartClass &&
      a.importUri == b.importUri &&
      a.constFriendly == b.constFriendly &&
      a.canAcceptChildren == b.canAcceptChildren;
}

bool _propertyEquals(PropertyMetadata a, PropertyMetadata b) {
  return a.name == b.name &&
      a.type == b.type &&
      a.required == b.required &&
      a.isList == b.isList &&
      a.isChildProperty == b.isChildProperty &&
      a.supportsBinding == b.supportsBinding &&
      a.supportsExpression == b.supportsExpression &&
      a.defaultValue == b.defaultValue &&
      _listEquals(a.enumValues, b.enumValues);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
