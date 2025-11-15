/// Emits Dart code from analyzed XAML elements.
library;

import 'binding_analyzer.dart';

/// Responsible for converting analyzed elements into Dart source.
class DartEmitter {
  DartEmitter({BindingCodeGenerator? bindingGenerator})
      : bindingGenerator = bindingGenerator ?? const BindingCodeGenerator();

  final BindingCodeGenerator bindingGenerator;
  int _visualStateDepth = 0;

  String emitWidget(
    AnalyzedElement element, {
    String functionName = 'buildXamlWidget',
  }) {
    final writer = _CodeWriter();
    writer.writeln(
      'Widget $functionName(BuildContext context, dynamic vm) {',
    );
    writer.indent();
    writer.write('return ');
    _emitElement(element, writer, templateContext: null);
    writer.writeln(';');
    writer.outdent();
    writer.writeln('}');
    return writer.toString();
  }

  String _valueExpression(
    PropertyValueDescription value,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    final buffer = _CodeWriter();
    _emitValue(value, buffer, templateContext, visualStateContext);
    return buffer.toString();
  }

  void _emitElement(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
    bool allowVisualStateWrapping = true,
  }) {
    if (allowVisualStateWrapping && element.visualState != null) {
      _emitVisualStateWrapper(
        element,
        writer,
        templateContext: templateContext,
      );
      return;
    }
    final isConstElement = _canBeConst(element);
    final buffer = StringBuffer();
    if (isConstElement) {
      buffer.write('const ');
    }
    buffer.write('${element.metadata.dartClass}');
    writer.writeln('${buffer.toString()}(');
    writer.indent();

    final positionalProps = <AnalyzedProperty>[];
    final namedProps = <AnalyzedProperty>[];
    for (final prop in element.properties) {
      if (prop.metadata.positionalIndex != null) {
        positionalProps.add(prop);
      } else {
        namedProps.add(prop);
      }
    }
    positionalProps.sort(
      (a, b) =>
          a.metadata.positionalIndex!.compareTo(b.metadata.positionalIndex!),
    );

    for (final prop in positionalProps) {
      _emitValue(
        prop.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(',');
    }

    if (element.name != null &&
        !element.properties.any((prop) => prop.metadata.name == 'key')) {
      writer.write("key: ValueKey('${element.name}'),");
      writer.writeln();
    }

    for (final prop in namedProps) {
      writer.write('${prop.metadata.name}: ');
      _emitValue(
        prop.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(',');
    }

    if (element.children.isNotEmpty) {
      final childProperty = element.metadata.properties['child'] ??
          element.metadata.properties['children'];
      if (childProperty != null) {
        if (childProperty.isList) {
          writer.writeln('${childProperty.name}: [');
          writer.indent();
          for (final child in element.children) {
            _emitElement(
              child,
              writer,
              templateContext: templateContext,
              visualStateContext: visualStateContext,
            );
            writer.writeln(',');
          }
          writer.outdent();
          writer.writeln('],');
        } else if (element.children.length == 1) {
          writer.write('${childProperty.name}: ');
          _emitElement(
            element.children.first,
            writer,
            templateContext: templateContext,
            visualStateContext: visualStateContext,
          );
          writer.writeln(',');
        }
      }
    }

    writer.outdent();
    writer.write(')');
  }

  void _emitValue(
    PropertyValueDescription value,
    _CodeWriter writer,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    switch (value) {
      case VisualStatePropertyValue visualStateValue:
        final stateVar = visualStateContext?.stateVariable ?? 'stateValues';
        final accessor =
            "$stateVar.get<${visualStateValue.propertyType}>('${visualStateValue.propertyName}')";
        if (visualStateValue.fallback != null) {
          final fallback = _valueExpression(
            visualStateValue.fallback!,
            templateContext,
            visualStateContext,
          );
          writer.write('$accessor ?? $fallback');
        } else {
          writer.write(accessor);
        }
        break;
      case LiteralPropertyValue expressionValue:
        writer.write(expressionValue.expression);
      case BindingPropertyValue bindingValue:
        writer.write(
          bindingGenerator.bindingExpression(bindingValue),
        );
      case WirePropertyValue wireValue:
        writer.write(bindingGenerator.wireExpression(wireValue));
      case ResourcePropertyValue resourceValue:
        writer.write(bindingGenerator.resourceExpression(resourceValue));
      case ElementPropertyValue elementValue:
        _emitElement(
          elementValue.element,
          writer,
          templateContext: templateContext,
        );
      case TemplatePropertyValue templateValue:
        final childContext = TemplateEmissionContext(
          itemVar: templateValue.itemAlias ?? 'item',
          indexVar: templateValue.indexAlias ?? 'index',
        );
        writer.write(
          '((context, ${childContext.itemVar}, ${childContext.indexVar}) {',
        );
        writer.indent();
        writer.write('return ');
        _emitElement(
          templateValue.template,
          writer,
          templateContext: childContext,
          visualStateContext: visualStateContext,
        );
        writer.writeln(';');
        writer.outdent();
        writer.write('})');
      case TemplateBindingValue templateBinding:
        final alias = templateBinding.kind == TemplateBindingKind.item
            ? templateContext?.itemVar ?? 'item'
            : templateContext?.indexVar ?? 'index';
        if (templateBinding.propertyPath == null ||
            templateBinding.propertyPath!.isEmpty) {
          writer.write(alias);
        } else {
          writer.write('$alias.${templateBinding.propertyPath}');
        }
    }
  }

  void _emitVisualStateWrapper(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
  }) {
    final descriptor = element.visualState!;
    final stateVar = '_vs${_visualStateDepth++}';
    writer.writeln('VisualStateBuilder(');
    writer.indent();
    writer.writeln('states: [');
    writer.indent();
    for (final state in descriptor.states) {
      writer.writeln('VisualState(');
      writer.indent();
      writer.writeln("name: '${state.name}',");
      if (state.durationExpression != null) {
        writer.writeln('duration: ${state.durationExpression},');
      }
      if (state.curveExpression != null) {
        writer.writeln('curve: ${state.curveExpression},');
      }
      writer.writeln('properties: [');
      writer.indent();
      for (final setter in state.properties) {
        writer.writeln('VisualStateProperty(');
        writer.indent();
        writer.writeln("name: '${setter.propertyName}',");
        writer.writeln('value: ${setter.expression},');
        writer.outdent();
        writer.writeln('),');
      }
      writer.outdent();
      writer.writeln('],');
      writer.outdent();
      writer.writeln('),');
    }
    writer.outdent();
    writer.writeln('],');

    if (descriptor.triggers.isNotEmpty) {
      writer.writeln('triggers: [');
      writer.indent();
      for (final trigger in descriptor.triggers) {
        writer.writeln('VisualStateTrigger<${trigger.valueType}>(');
        writer.indent();
        writer.writeln("stateName: '${trigger.stateName}',");
        final bindingValue = BindingPropertyValue(
          binding: trigger.binding,
          propertyType: 'ValueListenable<${trigger.valueType}>',
        );
        writer.writeln(
          'listenable: ${bindingGenerator.bindingExpression(bindingValue)},',
        );
        if (trigger.equalsExpression != null) {
          writer.writeln('equals: ${trigger.equalsExpression},');
        }
        if (trigger.negate) {
          writer.writeln('predicate: (value) => value is bool ? !value : value == null,');
        }
        writer.outdent();
        writer.writeln('),');
      }
      writer.outdent();
      writer.writeln('],');
    }

    if (descriptor.stateBinding != null) {
      final bindingValue = BindingPropertyValue(
        binding: descriptor.stateBinding!.binding,
        propertyType: descriptor.stateBinding!.valueType,
      );
      writer.writeln(
        'stateListenable: ${bindingGenerator.bindingExpression(bindingValue)},',
      );
    }
    if (descriptor.initialState != null) {
      writer.writeln("initialState: '${descriptor.initialState}',");
    }
    if (descriptor.defaultDurationExpression != null) {
      writer.writeln(
        'defaultDuration: ${descriptor.defaultDurationExpression},',
      );
    }
    if (descriptor.defaultCurveExpression != null) {
      writer.writeln('defaultCurve: ${descriptor.defaultCurveExpression},');
    }
    writer.writeln('builder: (context, $stateVar) {');
    writer.indent();
    writer.write('return ');
    _emitElement(
      element,
      writer,
      templateContext: templateContext,
      visualStateContext: VisualStateEmissionContext(stateVar),
      allowVisualStateWrapping: false,
    );
    writer.writeln(';');
    writer.outdent();
    writer.writeln('},');
    writer.outdent();
    writer.write(')');
  }

  bool _canBeConst(AnalyzedElement element) {
    if (!element.metadata.constFriendly) {
      return false;
    }
    if (element.children.isNotEmpty) {
      return false;
    }
    for (final prop in element.properties) {
      final value = prop.value;
      if (value is! LiteralPropertyValue || !value.isConst) {
        return false;
      }
    }
    return true;
  }
}

/// Generates snippets for bindings/resources/wires.
class BindingCodeGenerator {
  const BindingCodeGenerator();

  String bindingExpression(BindingPropertyValue value) {
    final pathLiteral = _quote(value.binding.path);
    final type = value.propertyType;
    return 'xamlBind<$type>(context, vm, $pathLiteral)';
  }

  String wireExpression(WirePropertyValue value) {
    final args = value.arguments.join(', ');
    if (value.arguments.isEmpty) {
      return 'vm.${value.methodName}';
    }
    return '() => vm.${value.methodName}($args)';
  }

  String resourceExpression(ResourcePropertyValue value) {
    final keyLiteral = _quote(value.key);
    final suffix = value.isDynamic ? ', dynamic: true' : '';
    return 'xamlResource(context, $keyLiteral$suffix)';
  }

  String _quote(String input) => "'${input.replaceAll("'", r"\'")}'";
}

class TemplateEmissionContext {
  const TemplateEmissionContext({
    required this.itemVar,
    required this.indexVar,
  });

  final String itemVar;
  final String indexVar;
}

class _CodeWriter {
  final _buffer = StringBuffer();
  int _indent = 0;
  bool _needIndent = true;

  void indent() => _indent++;

  void outdent() {
    if (_indent > 0) {
      _indent--;
    }
  }

  void write(String text) {
    _maybeWriteIndent();
    _buffer.write(text);
  }

  void writeln([String text = '']) {
    if (text.isEmpty) {
      _buffer.writeln();
      _needIndent = true;
      return;
    }
    _maybeWriteIndent();
    _buffer.writeln(text);
    _needIndent = true;
  }

  void _maybeWriteIndent() {
    if (_needIndent) {
      _buffer.write('  ' * _indent);
      _needIndent = false;
    }
  }

  @override
  String toString() => _buffer.toString();
}

class VisualStateEmissionContext {
  const VisualStateEmissionContext(this.stateVariable);

  final String stateVariable;
}
