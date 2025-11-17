/// Models source-map entries linking generated Dart lines to XAML origins.
library;

import 'ast.dart';

/// Describes a single mapping between generated Dart and original XAML spans.
class SourceMapEntry {
  const SourceMapEntry({
    required this.generatedLine,
    required this.generatedColumn,
    required this.originalLine,
    required this.originalColumn,
    required this.originalLength,
    this.originalUri,
    this.nodeName,
    this.dartClass,
  });

  final int generatedLine;
  final int generatedColumn;
  final int originalLine;
  final int originalColumn;
  final int originalLength;
  final String? originalUri;
  final String? nodeName;
  final String? dartClass;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'generatedLine': generatedLine,
      'generatedColumn': generatedColumn,
      'originalLine': originalLine,
      'originalColumn': originalColumn,
      'originalLength': originalLength,
      if (originalUri != null) 'source': originalUri,
      if (nodeName != null && nodeName!.isNotEmpty) 'node': nodeName,
      if (dartClass != null && dartClass!.isNotEmpty) 'dart': dartClass,
    };
  }
}

/// Aggregates all source map entries for a compilation unit.
class GeneratedSourceMap {
  const GeneratedSourceMap({
    this.sourceUri,
    this.entries = const [],
  });

  final Uri? sourceUri;
  final List<SourceMapEntry> entries;

  bool get isEmpty => entries.isEmpty;
  bool get isNotEmpty => entries.isNotEmpty;

  Map<String, Object?> toJson({Uri? generatedUri}) {
    return <String, Object?>{
      'version': 1,
      if (sourceUri != null) 'source': sourceUri.toString(),
      if (generatedUri != null) 'generated': generatedUri.toString(),
      'mappings': entries.map((entry) => entry.toJson()).toList(),
    };
  }
}

/// Helper that collects source map entries during emission.
class SourceMapBuilder {
  final List<SourceMapEntry> _entries = [];

  void record({
    required XamlLocation location,
    required int generatedLine,
    required int generatedColumn,
    String? nodeName,
    String? dartClass,
  }) {
    if (location.line < 0 ||
        location.column < 0 ||
        generatedLine <= 0 ||
        generatedColumn <= 0) {
      return;
    }
    final entry = SourceMapEntry(
      generatedLine: generatedLine,
      generatedColumn: generatedColumn,
      originalLine: location.line,
      originalColumn: location.column,
      originalLength: location.length,
      originalUri: location.uri?.toString(),
      nodeName: nodeName,
      dartClass: dartClass,
    );
    _entries.add(entry);
  }

  GeneratedSourceMap build({Uri? sourceUri}) {
    return GeneratedSourceMap(
      sourceUri: sourceUri,
      entries: List.unmodifiable(_entries),
    );
  }
}
