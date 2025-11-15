import 'dart:async';

import 'package:build/build.dart';
import 'package:path/path.dart' as p;

import '../dart2xaml.dart';

Builder xamlBuilder(BuilderOptions options) {
  final registryAsset = options.config['registry'] as String? ??
      'assets/registry/flutter_core.json';
  return _XamlBuilder(registryAsset);
}

class _XamlBuilder implements Builder {
  _XamlBuilder(this.registryAssetPath);

  final String registryAssetPath;

  @override
  Map<String, List<String>> get buildExtensions => const {
        '.xaml': ['.xaml.dart'],
      };

  @override
  FutureOr<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    final registryAsset = AssetId(buildStep.inputId.package, registryAssetPath);
    if (!await buildStep.canRead(registryAsset)) {
      log.warning('Registry asset not found: $registryAssetPath');
      return;
    }
    final registryContent = await buildStep.readAsString(registryAsset);
    final registry = WidgetRegistry.fromJson(registryContent);
    final source = await buildStep.readAsString(input);

    final parser = XamlParser();
    final document = parser.parse(source, uri: input.uri);
    final analyzer = BindingAnalyzer(registry: registry);
    final analyzed = analyzer.analyze(document);

    final emitter = DartEmitter();
    final widgetCode = emitter.emitWidget(
      analyzed,
      functionName: _functionNameFor(input),
    );

    final imports = <String>{
      'package:xaml_runtime/runtime.dart',
      'package:flutter/foundation.dart',
      ..._collectImports(analyzed),
    };

    final output = input.changeExtension('.xaml.dart');
    await buildStep.writeAsString(
      output,
      '// GENERATED CODE - DO NOT MODIFY\n'
      '// Source: ${input.uri}\n'
      '${imports.map((uri) => "import '$uri';").join('\n')}\n'
      '$widgetCode\n',
    );
  }

  String _functionNameFor(AssetId id) {
    final segments = p.basenameWithoutExtension(id.path).split('_');
    final camel = segments.map((segment) {
      if (segment.isEmpty) return '';
      return segment[0].toUpperCase() + segment.substring(1);
    }).join();
    return 'build$camel';
  }

  Set<String> _collectImports(AnalyzedElement element) {
    final imports = <String>{element.metadata.importUri};
    for (final child in element.children) {
      imports.addAll(_collectImports(child));
    }
    return imports;
  }
}
