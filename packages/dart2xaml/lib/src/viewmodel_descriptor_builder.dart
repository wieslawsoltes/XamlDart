/// Builds view-model adapter descriptors from analyzed bindings.
library;

import 'ast.dart';
import 'binding_analyzer.dart';
import 'viewmodel_descriptor.dart';

ViewModelDescriptor? buildViewModelDescriptor(AnalyzedDocument document) {
  final typeReference = document.dataType;
  if (typeReference == null) {
    return null;
  }
  if (document.bindings.isEmpty) {
    return null;
  }

  final listenables = <String, ViewModelListenableDescriptor>{};
  final values = <String, ViewModelValueDescriptor>{};
  final commands = <String, ViewModelCommandDescriptor>{};
  final kinds = <String, _DescriptorCategory>{};

  for (final usage in document.bindings) {
    if (!_isVmSource(usage.binding.source)) {
      continue;
    }
    final path = usage.binding.path.trim();
    if (path.isEmpty) {
      continue;
    }

    if (usage.resultKind == BindingResultKind.listenable) {
      final listenableType = _normalizeListenableValueType(
        usage.listenableValueType,
      );
      final shouldRecord = _promoteDescriptor(
        path,
        _DescriptorCategory.listenable,
        kinds,
        values,
        listenables,
        commands,
      );
      if (!shouldRecord) {
        continue;
      }
      listenables[path] = ViewModelListenableDescriptor(
        path: path,
        expression: _vmExpressionForPath(path),
        valueType: listenableType,
      );
      continue;
    }

    if (usage.resultKind == BindingResultKind.command) {
      final shouldRecord = _promoteDescriptor(
        path,
        _DescriptorCategory.command,
        kinds,
        values,
        listenables,
        commands,
      );
      if (!shouldRecord) {
        continue;
      }
      commands[path] = ViewModelCommandDescriptor(
        name: path,
        expression: _vmExpressionForPath(path),
      );
      continue;
    }

    final shouldRecord = _promoteDescriptor(
      path,
      _DescriptorCategory.value,
      kinds,
      values,
      listenables,
      commands,
    );
    if (!shouldRecord) {
      continue;
    }
    values[path] = ViewModelValueDescriptor(
      path: path,
      getterExpression: _vmExpressionForPath(path),
      setterExpression: _needsSetter(usage.binding.mode)
          ? _vmSetterExpressionForPath(path, usage.propertyType)
          : null,
      valueType: _stripNullability(usage.propertyType),
    );
  }

  final wireCommands = _collectWireMethods(document.root)
      .map((method) => ViewModelWireDescriptor(name: method))
      .toList(growable: false);

  if (listenables.isEmpty &&
      values.isEmpty &&
      commands.isEmpty &&
      wireCommands.isEmpty) {
    return null;
  }

  final adapterClassName =
      '${_normalizeIdentifier(typeReference.typeName)}BindingAdapter';
  final imports = <String>[];
  final vmImport = typeReference.importUri;
  if (vmImport != null && vmImport.isNotEmpty) {
    imports.add(vmImport);
  }
  imports.add('package:flutter/foundation.dart');

  return ViewModelDescriptor(
    className: typeReference.typeName,
    adapterClassName: adapterClassName,
    dataType: typeReference.typeName,
    imports: imports,
    listenables: listenables.values.toList(growable: false),
    values: values.values.toList(growable: false),
    commands: commands.values.toList(growable: false),
    wireCommands: wireCommands,
  );
}

bool _isVmSource(BindingSourceDescriptor? source) {
  return source == null || source.type == BindingSourceType.viewModel;
}

enum _DescriptorCategory { command, listenable, value }

bool _promoteDescriptor(
  String path,
  _DescriptorCategory category,
  Map<String, _DescriptorCategory> kinds,
  Map<String, ViewModelValueDescriptor> values,
  Map<String, ViewModelListenableDescriptor> listenables,
  Map<String, ViewModelCommandDescriptor> commands,
) {
  final existing = kinds[path];
  if (existing == category) {
    return false;
  }
  if (existing != null) {
    if (existing.index <= category.index) {
      return false;
    }
    switch (existing) {
      case _DescriptorCategory.command:
        commands.remove(path);
        break;
      case _DescriptorCategory.listenable:
        listenables.remove(path);
        break;
      case _DescriptorCategory.value:
        values.remove(path);
        break;
    }
  }
  kinds[path] = category;
  return true;
}

String _normalizeListenableValueType(String? valueType) {
  final trimmed = valueType?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return 'dynamic';
  }
  return trimmed;
}

String _vmExpressionForPath(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) {
    return 'vm';
  }
  return 'vm.$trimmed';
}

String _vmSetterExpressionForPath(String path, String propertyType) {
  final valueType = _stripNullability(propertyType);
  final expression = _vmExpressionForPath(path);
  return '$expression = {value} as $valueType';
}

bool _needsSetter(BindingMode mode) {
  return mode == BindingMode.twoWay || mode == BindingMode.oneWayToSource;
}

String _stripNullability(String type) {
  final trimmed = type.trim();
  if (trimmed.endsWith('?')) {
    return trimmed.substring(0, trimmed.length - 1);
  }
  return trimmed;
}

String _normalizeIdentifier(String input) {
  final buffer = StringBuffer();
  for (final codeUnit in input.codeUnits) {
    final char = String.fromCharCode(codeUnit);
    if (_isIdentifierChar(char)) {
      buffer.write(char);
    }
  }
  final sanitized = buffer.isEmpty ? 'GeneratedVm' : buffer.toString();
  final startsWithLetter = RegExp(r'^[a-zA-Z_]').hasMatch(sanitized);
  if (!startsWithLetter) {
    return '_$sanitized';
  }
  return sanitized;
}

bool _isIdentifierChar(String char) {
  final code = char.codeUnitAt(0);
  final isLetter =
      (code >= 65 && code <= 90) || (code >= 97 && code <= 122) || char == '_';
  final isDigit = code >= 48 && code <= 57;
  return isLetter || isDigit;
}

Set<String> _collectWireMethods(AnalyzedElement element) {
  final methods = <String>{};
  _visitElementForWireMethods(element, methods);
  return methods;
}

void _visitElementForWireMethods(
  AnalyzedElement element,
  Set<String> methods,
) {
  for (final property in element.properties) {
    _collectWireMethodsFromValue(property.value, methods);
  }
  for (final child in element.children) {
    _visitElementForWireMethods(child, methods);
  }
  for (final resource in element.resources) {
    _collectWireMethodsFromValue(resource.value, methods);
  }
}

void _collectWireMethodsFromValue(
  PropertyValueDescription value,
  Set<String> methods,
) {
  if (value is WirePropertyValue) {
    if (value.methodName.isNotEmpty) {
      methods.add(value.methodName);
    }
    return;
  }
  if (value is ElementPropertyValue) {
    _visitElementForWireMethods(value.element, methods);
    return;
  }
  if (value is ElementListPropertyValue) {
    for (final child in value.elements) {
      _visitElementForWireMethods(child, methods);
    }
    return;
  }
  if (value is TemplatePropertyValue) {
    _visitElementForWireMethods(value.template, methods);
    return;
  }
  if (value is VisualStatePropertyValue) {
    final fallback = value.fallback;
    if (fallback != null) {
      _collectWireMethodsFromValue(fallback, methods);
    }
  }
}
