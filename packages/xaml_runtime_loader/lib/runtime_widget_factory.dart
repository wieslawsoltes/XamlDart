import 'package:collection/collection.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'src/runtime_parser.dart';

typedef RuntimeWidgetBuilder = Widget Function(RuntimeBuildContext context);

class RuntimeWidgetFactory<TVm extends Object> {
  const RuntimeWidgetFactory(this.builders);

  final Map<String, RuntimeWidgetBuilder> builders;

  Widget build(
    RuntimeXamlElement element,
    BuildContext buildContext,
    TVm vm,
    ViewModelAdapter<TVm> adapter, {
    _TemplateScope? scope,
  }) {
    final builder = builders[element.metadata.tagName];
    if (builder == null) {
      return const SizedBox.shrink();
    }
    final context = _RuntimeBuildContext<TVm>(
      element: element,
      vm: vm,
      adapter: adapter,
      factory: this,
      scope: scope,
      buildContext: buildContext,
    );
    final widget = builder(context);
    return _wrapDirectives(context, widget);
  }

  Widget _wrapDirectives(
    _RuntimeBuildContext<TVm> context,
    Widget child,
  ) {
    Widget result = child;
    for (final directive in context.element.directiveChildren) {
      switch (directive.name) {
        case 'If':
          final testPath = _bindingPath(directive.properties['test']);
          final testValue = testPath != null
              ? context.adapter.getValue<bool>(testPath)
              : false;
          final directiveChild = directive.elementChildren.isNotEmpty
              ? build(
                  directive.elementChildren.first,
                  context.buildContext,
                  context.vm,
                  context.adapter,
                  scope: context.scope,
                )
              : const SizedBox.shrink();
          result = XamlIf(test: testValue ?? false, child: directiveChild);
          break;
        case 'For':
          final itemsPath = _bindingPath(directive.properties['items']);
          final items = itemsPath != null
              ? context.adapter.getValue<Iterable<dynamic>>(itemsPath) ??
                  const []
              : const <dynamic>[];
          final alias = directive.properties['as'] ?? 'item';
          final childElement = directive.elementChildren.isEmpty
              ? null
              : directive.elementChildren.first;
          result = XamlFor<dynamic>(
            items: items,
            builder: (innerContext, item, index) {
              if (childElement == null) {
                return const SizedBox.shrink();
              }
              final templateScope = _TemplateScope(
                itemAlias: alias,
                item: item,
                indexAlias: 'index',
                index: index,
              );
              return build(
                childElement,
                context.buildContext,
                context.vm,
                context.adapter,
                scope: templateScope,
              );
            },
          );
          break;
        default:
          break;
      }
    }
    return result;
  }

  T? resolveValue<T>(
    RuntimePropertyValue value,
    _RuntimeBuildContext<TVm> context,
  ) {
    if (value is RuntimeBindingValue) {
      final path = value.binding.path;
      final scoped = context.scope?.resolveBinding<T>(path);
      if (scoped != null) {
        return scoped;
      }
      return context.adapter.getValue<T>(path);
    }
    if (value is RuntimeResourceValue) {
      return xamlResource<T>(
        context.buildContext,
        value.key,
        dynamic: value.isDynamic,
      );
    }
    if (value is RuntimeWireValue) {
      final callback = context.adapter.command(value.methodName);
      if (value.arguments.isEmpty) {
        return callback as T?;
      }
      return (() {
        callback();
      }) as T?;
    }
    if (value is RuntimeLiteralValue) {
      return value.expression as T;
    }
    return null;
  }

  String? _bindingPath(String? raw) {
    if (raw == null) {
      return null;
    }
    final match = RegExp(r'path=([^\s}]+)').firstMatch(raw);
    return match?.group(1);
  }
}

abstract class RuntimeBuildContext {
  Widget? child(String propertyName);

  Widget requireChild(String propertyName);

  List<Widget> children(String propertyName);

  T? value<T>(String propertyName);

  T requireValue<T>(String propertyName);
}

class _RuntimeBuildContext<TVm extends Object> implements RuntimeBuildContext {
  _RuntimeBuildContext({
    required this.element,
    required this.vm,
    required this.adapter,
    required this.factory,
    required this.buildContext,
    this.scope,
  });

  final RuntimeXamlElement element;
  final TVm vm;
  final ViewModelAdapter<TVm> adapter;
  final RuntimeWidgetFactory<TVm> factory;
  final BuildContext buildContext;
  final _TemplateScope? scope;

  @override
  Widget? child(String propertyName) {
    final elements = _childElements(propertyName);
    if (elements.isEmpty) {
      return null;
    }
    return factory.build(
      elements.first,
      buildContext,
      vm,
      adapter,
      scope: scope,
    );
  }

  @override
  Widget requireChild(String propertyName) {
    final builtChild = child(propertyName);
    if (builtChild == null) {
      throw StateError(
        'Child property \"$propertyName\" missing on ${element.metadata.tagName}.',
      );
    }
    return builtChild;
  }

  @override
  List<Widget> children(String propertyName) {
    final elements = _childElements(propertyName);
    if (elements.isEmpty) {
      return const [];
    }
    return elements
        .map(
          (child) => factory.build(
            child,
            buildContext,
            vm,
            adapter,
            scope: scope,
          ),
        )
        .toList();
  }

  @override
  T? value<T>(String propertyName) {
    final prop = _property(propertyName);
    if (prop == null) {
      return null;
    }
    return factory.resolveValue<T>(prop.value, this);
  }

  @override
  T requireValue<T>(String propertyName) {
    final result = value<T>(propertyName);
    if (result == null) {
      throw StateError(
        'Property "$propertyName" missing on ${element.metadata.tagName}.',
      );
    }
    return result;
  }

  RuntimeXamlProperty? _property(String name) =>
      element.properties.firstWhereOrNull(
        (prop) => prop.metadata.name == name,
      );

  List<RuntimeXamlElement> _childElements(String propertyName) {
    final explicit = element.children
        .where((child) => child.propertyName == propertyName)
        .map((child) => child.element)
        .toList();
    if (explicit.isNotEmpty) {
      return explicit;
    }
    final propertyMetadata = element.metadata.properties[propertyName];
    if (propertyMetadata == null) {
      return const [];
    }
    final defaultChildren = element.children
        .where((child) => child.propertyName == null)
        .map((child) => child.element)
        .toList();
    if (propertyMetadata.isList) {
      return _isDefaultListProperty(propertyName) ? defaultChildren : const [];
    }
    if (propertyMetadata.isChildProperty) {
      if (_isDefaultChildProperty(propertyName) && defaultChildren.isNotEmpty) {
        return [defaultChildren.first];
      }
    }
    return const [];
  }

  bool _isDefaultListProperty(String propertyName) {
    final listProps = element.metadata.properties.values
        .where((prop) => prop.isList)
        .toList();
    if (listProps.length == 1) {
      return listProps.first.name == propertyName;
    }
    return false;
  }

  bool _isDefaultChildProperty(String propertyName) {
    final childProps = element.metadata.properties.values
        .where((prop) => prop.isChildProperty && !prop.isList)
        .toList();
    if (childProps.length == 1) {
      return childProps.first.name == propertyName;
    }
    return false;
  }
}

class _TemplateScope {
  const _TemplateScope({
    required this.itemAlias,
    required this.item,
    required this.indexAlias,
    required this.index,
  });

  final String itemAlias;
  final Object? item;
  final String indexAlias;
  final int index;

  T? resolveBinding<T>(String path) {
    if (path == itemAlias) {
      return item as T?;
    }
    if (path == indexAlias) {
      return index as T?;
    }
    return null;
  }
}
