/// Shared compilation pipeline utilities for CLI/build_runner consumers.
library;

import 'dart:collection';

import 'package:path/path.dart' as p;

import 'ast.dart';
import 'binding_analyzer.dart';
import 'dart_emitter.dart';
import 'registry.dart';
import 'source_map.dart';
import 'viewmodel_adapter_generator.dart';
import 'viewmodel_descriptor_builder.dart';
import 'xaml_parser.dart';

/// Encapsulates the settings required to compile a XAML document.
class XamlCompilationRequest {
  const XamlCompilationRequest({
    required this.source,
    required this.uri,
    required this.registry,
    this.functionName,
  });

  final String source;
  final Uri uri;
  final WidgetRegistry registry;
  final String? functionName;
}

/// Output produced by [XamlCompiler] after a successful compilation.
class XamlCompilationResult {
  const XamlCompilationResult({
    required this.document,
    required this.analyzedDocument,
    required this.widgetCode,
    required this.widgetImports,
    this.adapterCode,
    this.adapterSignature,
    this.adapterDataType,
    this.sourceMap,
  });

  final XamlDocument document;
  final AnalyzedDocument analyzedDocument;
  final String widgetCode;
  final List<String> widgetImports;
  final String? adapterCode;
  final String? adapterSignature;
  final String? adapterDataType;
  final GeneratedSourceMap? sourceMap;
}

/// Orchestrates parsing, analysis, and emission for XAML documents.
class XamlCompiler {
  XamlCompiler({
    XamlParser? parser,
    DartEmitter? emitter,
  })  : parser = parser ?? XamlParser(),
        emitter = emitter ?? DartEmitter();

  final XamlParser parser;
  final DartEmitter emitter;

  XamlCompilationResult compile(XamlCompilationRequest request) {
    final document = parser.parse(request.source, uri: request.uri);
    final analyzer = BindingAnalyzer(registry: request.registry);
    final analyzed = analyzer.analyze(document);
    final emission = emitter.emitWidget(
      analyzed,
      functionName: request.functionName ?? 'buildXamlWidget',
      sourceUri: request.uri,
    );
    final widgetCode = emission.code;
    final widgetImports = LinkedHashSet<String>.of(_defaultImports)
      ..addAll(_collectElementImports(analyzed.root));
    final vmImport = analyzed.dataType?.importUri;
    if (vmImport != null && vmImport.isNotEmpty) {
      widgetImports.add(vmImport);
    }
    final importsList = List<String>.unmodifiable(widgetImports);
    final descriptor = buildViewModelDescriptor(analyzed);
    String? adapterCode;
    String? adapterSignature;
    String? adapterDataType;
    if (descriptor != null) {
      final adapterOutput =
          const ViewModelAdapterGenerator().generate(descriptor);
      adapterCode = adapterOutput.code;
      adapterSignature = adapterOutput.signature;
      adapterDataType = descriptor.dataType ?? descriptor.className;
    }
    return XamlCompilationResult(
      document: document,
      analyzedDocument: analyzed,
      widgetCode: widgetCode,
      widgetImports: importsList,
      adapterCode: adapterCode,
      adapterSignature: adapterSignature,
      adapterDataType: adapterDataType,
      sourceMap: emission.sourceMap,
    );
  }

  static final Set<String> _defaultImports = LinkedHashSet<String>.of({
    'package:xaml_runtime/runtime.dart',
    'package:flutter/foundation.dart',
    'package:flutter/widgets.dart',
  });

  Set<String> _collectElementImports(AnalyzedElement element) {
    final imports = LinkedHashSet<String>.of({element.metadata.importUri});
    for (final property in element.properties) {
      imports.addAll(_importsForValue(property.value));
    }
     for (final attached in element.attachedProperties) {
       final wrapperImport = attached.metadata.attachedWrapperImport;
       if (wrapperImport != null && wrapperImport.isNotEmpty) {
         imports.add(wrapperImport);
       }
       imports.addAll(_importsForValue(attached.value));
     }
    for (final child in element.children) {
      imports.addAll(_collectElementImports(child));
    }
    for (final resource in element.resources) {
      imports.addAll(_importsForValue(resource.value));
    }
    return imports;
  }

  Set<String> _importsForValue(PropertyValueDescription value) {
    if (value is ElementPropertyValue) {
      return _collectElementImports(value.element);
    }
    if (value is ElementListPropertyValue) {
      final imports = LinkedHashSet<String>();
      for (final element in value.elements) {
        imports.addAll(_collectElementImports(element));
      }
      return imports;
    }
    if (value is TemplatePropertyValue) {
      return _collectElementImports(value.template);
    }
    if (value is VisualStatePropertyValue) {
      final imports = LinkedHashSet<String>();
      if (value.fallback != null) {
        imports.addAll(_importsForValue(value.fallback!));
      }
      return imports;
    }
    return LinkedHashSet<String>();
  }
}

/// Generates a PascalCase widget-factory name from the input file path.
String widgetFunctionNameForPath(String path) {
  final basename = p.basenameWithoutExtension(path);
  final segments = basename.split('_');
  final buffer = StringBuffer('build');
  for (final segment in segments) {
    if (segment.isEmpty) {
      continue;
    }
    buffer
      ..write(segment[0].toUpperCase())
      ..write(segment.substring(1));
  }
  return buffer.toString();
}
