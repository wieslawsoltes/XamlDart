/// Emits Dart code from analyzed XAML elements.
library;

import 'binding_analyzer.dart';

/// Responsible for converting analyzed elements into Dart source.
class DartEmitter {
  DartEmitter({BindingCodeGenerator? bindingGenerator})
      : bindingGenerator = bindingGenerator ?? const BindingCodeGenerator();

  final BindingCodeGenerator bindingGenerator;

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

  void _emitElement(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
  }) {
    final isConstElement = _canBeConst(element);
    final buffer = StringBuffer();
    if (isConstElement) {
      buffer.write('const ');
    }
    buffer.write('${element.metadata.dartClass}');
    writer.writeln('${buffer.toString()}(');
    writer.indent();
    if (element.name != null &&
        !element.properties.any((prop) => prop.metadata.name == 'key')) {
      writer.write("key: ValueKey('${element.name}'),");
      writer.writeln();
    }

    for (final prop in element.properties) {
      writer.write('${prop.metadata.name}: ');
      _emitValue(prop.value, writer, templateContext);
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
            _emitElement(child, writer, templateContext: templateContext);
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
  ) {
    switch (value) {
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
