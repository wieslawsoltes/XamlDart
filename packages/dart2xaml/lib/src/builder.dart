import 'dart:async';
import 'dart:convert';

import 'package:build/build.dart';

import '../dart2xaml.dart';

Builder xamlBuilder(BuilderOptions options) {
  final registryAsset = options.config['registry'] as String? ??
      'assets/registry/flutter_core.json';
  return _XamlBuilder(registryAsset);
}

class _XamlBuilder implements Builder {
  _XamlBuilder(this.registryAssetPath) : compiler = XamlCompiler();

  final String registryAssetPath;
  final XamlCompiler compiler;

  @override
  Map<String, List<String>> get buildExtensions => const {
        '.xaml': ['.xaml.dart', '.xaml.adapter.dart', '.xaml.dart.map'],
      };

  @override
  FutureOr<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (!input.path.startsWith('lib/')) {
      return;
    }
    final registryAsset = AssetId(buildStep.inputId.package, registryAssetPath);
    if (!await buildStep.canRead(registryAsset)) {
      log.warning('Registry asset not found: $registryAssetPath');
      return;
    }
    final registryContent = await buildStep.readAsString(registryAsset);
    final registry = WidgetRegistry.fromJson(registryContent);
    final source = await buildStep.readAsString(input);

    final compilation = compiler.compile(
      XamlCompilationRequest(
        source: source,
        uri: input.uri,
        registry: registry,
        functionName: widgetFunctionNameForPath(input.path),
      ),
    );

    final output = input.changeExtension('.xaml.dart');
    final widgetBuffer = StringBuffer()
      ..writeln('// GENERATED CODE - DO NOT MODIFY')
      ..writeln('// Source: ${input.uri}')
      ..writelnAll(compilation.widgetImports.map((uri) => "import '$uri';"))
      ..writeln()
      ..writeln(compilation.widgetCode);
    await buildStep.writeAsString(output, widgetBuffer.toString());

    final sourceMap = compilation.sourceMap;
    if (sourceMap != null && sourceMap.isNotEmpty) {
      final mapOutput = input.changeExtension('.xaml.dart.map');
      final mapJson =
          json.encode(sourceMap.toJson(generatedUri: output.uri));
      await buildStep.writeAsString(mapOutput, '$mapJson\n');
    }

    final adapterCode = compilation.adapterCode;
    if (adapterCode != null) {
      final adapterOutput = input.changeExtension('.xaml.adapter.dart');
      final adapterBuffer = StringBuffer()
        ..writeln('// GENERATED CODE - DO NOT MODIFY')
        ..writeln('// Source: ${input.uri}')
        ..writeln(adapterCode);
      await buildStep.writeAsString(adapterOutput, adapterBuffer.toString());
    }
  }
}

extension on StringBuffer {
  void writelnAll(Iterable<String> lines) {
    for (final line in lines) {
      writeln(line);
    }
  }
}
