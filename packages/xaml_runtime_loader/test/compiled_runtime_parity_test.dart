import 'dart:io';

import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

void main() {
  late WidgetRegistry registry;
  late XamlParser compilerParser;
  late RuntimeXamlParser runtimeParser;
  late BindingAnalyzer analyzer;
  late AnalyzedDocument analyzedDocument;
  late RuntimeXamlDocument runtimeDocument;
  late final String paritySource;

  setUpAll(() {
    const path = 'test/fixtures/parity_surface.xaml';
    paritySource = File(path).readAsStringSync();
  });

  setUp(() {
    registry = WidgetRegistry.fromJson(_registryJson);
    compilerParser = XamlParser();
    runtimeParser = RuntimeXamlParser(registry: registry);
    analyzer = BindingAnalyzer(registry: registry);
    final document = compilerParser.parse(paritySource);
    analyzedDocument = analyzer.analyze(document);
    runtimeDocument = runtimeParser.parse(paritySource);
  });

  test('resources, bindings, and directives stay in sync across pipelines', () {
    final page = analyzedDocument.root;
    final runtimePage = runtimeDocument.root;

    final compiledResourceKeys = page.resources.map((res) => res.key).toList();
    final runtimeResourceKeys =
        runtimePage.resources.map((res) => res.key).toList();
    expect(runtimeResourceKeys, compiledResourceKeys);

    final greetingResource =
        page.resources.firstWhere((res) => res.key == 'AccentGreeting');
    final runtimeGreeting = runtimePage.resources
        .firstWhere((res) => res.key == 'AccentGreeting');
    final greetingLiteral = greetingResource.value as LiteralPropertyValue;
    final runtimeGreetingLiteral =
        runtimeGreeting.value! as RuntimeLiteralValue;
    expect(runtimeGreetingLiteral.expression, greetingLiteral.expression);
    expect(runtimeGreetingLiteral.value, 'Welcome runtime');

    final scaffold = _directChildByTag(page, 'Scaffold');
    final runtimeScaffold = _runtimeChildByTag(runtimePage, 'Scaffold');

    final appBar = _propertyElement(scaffold, 'appBar');
    final runtimeAppBar = _runtimePropertyElement(runtimeScaffold, 'appBar');

    final title = _propertyElement(appBar, 'title');
    final runtimeTitle = _runtimePropertyElement(runtimeAppBar, 'title');
    final titleData =
        _propertyValue(title, 'data') as BindingPropertyValue;
    final runtimeTitleData =
        _runtimePropertyValue(runtimeTitle, 'data') as RuntimeBindingValue;
    expect(runtimeTitleData.binding.path, titleData.binding.path);

    final column = _propertyElement(scaffold, 'body');
    final runtimeColumn = _runtimePropertyElement(runtimeScaffold, 'body');

    final container = column.children
        .firstWhere((child) => child.metadata.tagName == 'Container');
    final runtimeContainer = _runtimeDefaultChildren(runtimeColumn)
        .firstWhere((child) => child.metadata.tagName == 'Container');
    final resourceText = container.children
        .firstWhere((child) => child.metadata.tagName == 'Text');
    final runtimeResourceText = _runtimeDefaultChildren(runtimeContainer)
        .firstWhere((child) => child.metadata.tagName == 'Text');

    final resourceValue =
        _propertyValue(resourceText, 'data') as ResourcePropertyValue;
    final runtimeResourceValue =
        _runtimePropertyValue(runtimeResourceText, 'data')
            as RuntimeResourceValue;
    expect(resourceValue.key, runtimeResourceValue.key);
    expect(resourceValue.isDynamic, runtimeResourceValue.isDynamic);

    final conditional = column.children
        .firstWhere((child) => child.metadata.dartClass == 'XamlIf');
    final runtimeIf = runtimeColumn.directiveChildren
        .firstWhere((directive) => directive.name == 'If');
    final runtimeElse = runtimeColumn.directiveChildren
        .firstWhere((directive) => directive.name == 'Else');

    final testBinding =
        _propertyValue(conditional, 'test') as BindingPropertyValue;
    expect(testBinding.binding.path, 'showDetails');
    expect(runtimeIf.properties['test'], '{bind path=showDetails}');

    final conditionalChild = (_propertyValue(
      conditional,
      'child',
    ) as ElementPropertyValue)
        .element;
    final runtimeConditionalChild = runtimeIf.elementChildren.single;
    final conditionalData =
        _propertyValue(conditionalChild, 'data') as BindingPropertyValue;
    final runtimeConditionalData = _runtimePropertyValue(
      runtimeConditionalChild,
      'data',
    ) as RuntimeBindingValue;
    expect(runtimeConditionalData.binding.path,
        conditionalData.binding.path);

    final elseChild = (_propertyValue(
      conditional,
      'elseChild',
    ) as ElementPropertyValue)
        .element;
    final runtimeElseChild = runtimeElse.elementChildren.single;
    final elseData =
        _propertyValue(elseChild, 'data') as ResourcePropertyValue;
    final runtimeElseData = _runtimePropertyValue(
      runtimeElseChild,
      'data',
    ) as RuntimeResourceValue;
    expect(elseData.key, runtimeElseData.key);

    final detailCounter = column.children
        .where((child) => child.metadata.tagName == 'Text')
        .last;
    final runtimeCounterText = _runtimeDefaultChildren(runtimeColumn)
        .where((child) => child.metadata.tagName == 'Text')
        .last;
    final counterBinding =
        _propertyValue(detailCounter, 'data') as BindingPropertyValue;
    final runtimeCounterBinding =
        _runtimePropertyValue(runtimeCounterText, 'data')
            as RuntimeBindingValue;
    expect(runtimeCounterBinding.binding.path,
        counterBinding.binding.path);
    expect(runtimeCounterBinding.binding.source?.type,
        counterBinding.binding.source?.type);
    expect(runtimeCounterBinding.binding.source?.name,
        counterBinding.binding.source?.name);

    final compiledBindingPaths = analyzedDocument.bindings
        .map((usage) => usage.binding.path)
        .toList()
      ..sort();
    final runtimeBindingPaths =
        _collectRuntimeBindings(runtimePage).map((binding) => binding.path).toList()
          ..sort();
    expect(runtimeBindingPaths, compiledBindingPaths);
  });

  test('literal coercion produces equivalent expressions and objects', () {
    final scaffold = _directChildByTag(analyzedDocument.root, 'Scaffold');
    final runtimeScaffold =
        _runtimeChildByTag(runtimeDocument.root, 'Scaffold');
    final column = _propertyElement(scaffold, 'body');
    final runtimeColumn = _runtimePropertyElement(runtimeScaffold, 'body');

    final container = column.children
        .firstWhere((child) => child.metadata.tagName == 'Container');
    final runtimeContainer = _runtimeDefaultChildren(runtimeColumn)
        .firstWhere((child) => child.metadata.tagName == 'Container');

    final paddingValue =
        _propertyValue(container, 'padding') as LiteralPropertyValue;
    final runtimePadding =
        _runtimePropertyValue(runtimeContainer, 'padding')
            as RuntimeLiteralValue;
    expect(runtimePadding.expression, paddingValue.expression);
    expect(runtimePadding.value, const EdgeInsets.all(12));

    final colorValue =
        _propertyValue(container, 'color') as LiteralPropertyValue;
    final runtimeColor =
        _runtimePropertyValue(runtimeContainer, 'color')
            as RuntimeLiteralValue;
    expect(runtimeColor.expression, colorValue.expression);
    expect(runtimeColor.value, const Color(0xFF336699));
  });
}

AnalyzedElement _directChildByTag(AnalyzedElement parent, String tagName) {
  return parent.children
      .firstWhere((child) => child.metadata.tagName == tagName);
}

AnalyzedElement _propertyElement(AnalyzedElement element, String name) {
  final property = element.properties
      .firstWhere((prop) => prop.metadata.name == name);
  final value = property.value;
  if (value is ElementPropertyValue) {
    return value.element;
  }
  if (value is ElementListPropertyValue) {
    return value.elements.first;
  }
  throw StateError('Property "$name" does not reference an element.');
}

RuntimeXamlElement _runtimeChildByTag(
  RuntimeXamlElement parent,
  String tagName,
) {
  return parent.children
      .map((child) => child.element)
      .firstWhere((element) => element.metadata.tagName == tagName);
}

RuntimeXamlElement _runtimePropertyElement(
  RuntimeXamlElement element,
  String name,
) {
  final matching = element.children
      .where((child) => child.propertyName == name)
      .map((child) => child.element)
      .toList();
  if (matching.isNotEmpty) {
    return matching.first;
  }
  final defaults = _runtimeDefaultChildren(element);
  return defaults.firstWhere((child) => child.metadata.tagName == name);
}

List<RuntimeXamlElement> _runtimeDefaultChildren(
  RuntimeXamlElement element,
) {
  return element.children
      .where((child) => child.propertyName == null)
      .map((child) => child.element)
      .toList();
}

PropertyValueDescription _propertyValue(
  AnalyzedElement element,
  String name,
) {
  return element.properties
      .firstWhere((prop) => prop.metadata.name == name)
      .value;
}

RuntimePropertyValue _runtimePropertyValue(
  RuntimeXamlElement element,
  String name,
) {
  return element.properties
      .firstWhere((prop) => prop.metadata.name == name)
      .value;
}

List<BindingExpression> _collectRuntimeBindings(RuntimeXamlElement element) {
  final bindings = <BindingExpression>[];

  void visit(RuntimeXamlElement node) {
    for (final property in node.properties) {
      final value = property.value;
      if (value is RuntimeBindingValue) {
        bindings.add(value.binding);
      }
    }
    for (final attached in node.attachedProperties) {
      final value = attached.value;
      if (value is RuntimeBindingValue) {
        bindings.add(value.binding);
      }
      for (final child in attached.children) {
        visit(child);
      }
    }
    for (final resource in node.resources) {
      final value = resource.value;
      if (value is RuntimeBindingValue) {
        bindings.add(value.binding);
      }
      final resourceElement = resource.element;
      if (resourceElement != null) {
        visit(resourceElement);
      }
    }
    for (final child in node.children) {
      visit(child.element);
    }
    for (final directive in node.directiveChildren) {
      for (final raw in directive.properties.values) {
        final binding = _parseDirectiveBinding(raw);
        if (binding != null) {
          bindings.add(binding);
        }
      }
      for (final directiveChild in directive.elementChildren) {
        visit(directiveChild);
      }
    }
    final visualState = node.visualState;
    if (visualState != null) {
      final stateBinding = visualState.stateBinding;
      if (stateBinding != null) {
        bindings.add(stateBinding);
      }
      for (final trigger in visualState.triggers) {
        bindings.add(trigger.binding);
      }
    }
  }

  visit(element);
  return bindings;
}

BindingExpression? _parseDirectiveBinding(String raw) {
  final trimmed = raw.trim();
  if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) {
    return null;
  }
  final inner = trimmed.substring(1, trimmed.length - 1).trim();
  final spaceIndex = inner.indexOf(' ');
  final keyword =
      (spaceIndex == -1 ? inner : inner.substring(0, spaceIndex)).trim();
  if (keyword.toLowerCase() != 'bind') {
    return null;
  }
  final argsString =
      spaceIndex == -1 ? '' : inner.substring(spaceIndex + 1).trim();
  final args = parseMarkupExtensionArgs(argsString);
  final modeValue = args['mode'];
  return BindingExpression(
    path: args['path'] ?? '',
    target: args['target'],
    converter: args['converter'],
    converterParameter: args['converterParameter'],
    mode: BindingMode.values.firstWhere(
          (mode) =>
              mode.name.toLowerCase() == (modeValue ?? '').toLowerCase(),
          orElse: () => BindingMode.oneWay,
        ),
    source: _bindingSourceFrom(args['source']),
  );
}

BindingSourceDescriptor? _bindingSourceFrom(String? raw) {
  if (raw == null) {
    return null;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final normalized = trimmed.toLowerCase();
  final separatorIndex = normalized.contains('=')
      ? normalized.indexOf('=')
      : normalized.indexOf(':');
  if (separatorIndex != -1) {
    final kind = normalized.substring(0, separatorIndex).trim();
    final name = trimmed.substring(separatorIndex + 1).trim();
    return _bindingSourceFromKind(kind, name);
  }
  return _bindingSourceFromKind(normalized, null);
}

BindingSourceDescriptor? _bindingSourceFromKind(String kind, String? name) {
  switch (kind) {
    case 'resource':
      return const BindingSourceDescriptor.resource();
    case 'viewmodel':
    case 'vm':
      return const BindingSourceDescriptor.viewModel();
    case 'element':
    case 'elementname':
      if (name == null || name.isEmpty) {
        return null;
      }
      return BindingSourceDescriptor.element(name);
    case 'template':
      if (name == null || name.isEmpty) {
        return null;
      }
      return BindingSourceDescriptor.template(name);
    default:
      return null;
  }
}

const _registryJson = '''
{
  "namespaces": [
    { "prefix": "", "uri": "urn:flutter", "package": "package:flutter/widgets.dart" },
    { "prefix": "x", "uri": "urn:fx", "package": "package:xaml_runtime/runtime.dart" }
  ],
  "widgets": [
    {
      "tag": "Page",
      "class": "FxPage",
      "import": "package:xaml_runtime/runtime.dart",
      "properties": {
        "child": { "name": "child", "type": "Widget", "isChildProperty": true }
      }
    },
    {
      "tag": "Scaffold",
      "class": "Scaffold",
      "import": "package:flutter/material.dart",
      "properties": {
        "body": { "name": "body", "type": "Widget", "isChildProperty": true },
        "appBar": { "name": "appBar", "type": "PreferredSizeWidget?", "isChildProperty": true }
      }
    },
    {
      "tag": "AppBar",
      "class": "AppBar",
      "import": "package:flutter/material.dart",
      "properties": {
        "title": { "name": "title", "type": "Widget", "isChildProperty": true },
        "actions": { "name": "actions", "type": "List<Widget>", "isList": true, "isChildProperty": true }
      }
    },
    {
      "tag": "Column",
      "class": "Column",
      "import": "package:flutter/widgets.dart",
      "properties": {
        "children": { "name": "children", "type": "List<Widget>", "isList": true, "isChildProperty": true },
        "mainAxisAlignment": { "name": "mainAxisAlignment", "type": "MainAxisAlignment" }
      }
    },
    {
      "tag": "Container",
      "class": "Container",
      "import": "package:flutter/widgets.dart",
      "properties": {
        "child": { "name": "child", "type": "Widget?", "isChildProperty": true },
        "padding": { "name": "padding", "type": "EdgeInsets" },
        "color": { "name": "color", "type": "Color" }
      }
    },
    {
      "tag": "Text",
      "class": "Text",
      "import": "package:flutter/widgets.dart",
      "properties": {
        "data": { "name": "data", "type": "String", "required": true }
      }
    },
    {
      "tag": "ElevatedButton",
      "class": "ElevatedButton",
      "import": "package:flutter/material.dart",
      "properties": {
        "onPressed": { "name": "onPressed", "type": "VoidCallback?", "supportsBinding": false },
        "child": { "name": "child", "type": "Widget", "isChildProperty": true }
      }
    }
  ]
}
''';
