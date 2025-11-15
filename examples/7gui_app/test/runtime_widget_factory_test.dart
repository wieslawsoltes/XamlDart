import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';

void main() {
  group('RuntimeWidgetFactory', () {
    testWidgets('wires adapter commands into builders', (tester) async {
      final element = RuntimeXamlElement(
        metadata: _spyMetadata,
        namespace: 'urn:test',
        directives: const [],
        directiveChildren: const [],
        properties: [
          RuntimeXamlProperty(
            metadata: _spyMetadata.properties['onPressed']!,
            value: const RuntimeWireValue(methodName: 'tap', arguments: []),
          ),
        ],
        children: const [],
      );
      final vm = _FakeVm();
      final adapter = _FakeAdapter(vm);
      final factory = RuntimeWidgetFactory<_FakeVm>(
        {
          'SpyWidget': _buildSpyWidget,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => factory.build(
              element,
              context,
              vm,
              adapter,
            ),
          ),
        ),
      );

      expect(_SpyWidget.lastHandler, isNotNull);
      _SpyWidget.lastHandler!();
      expect(adapter.commandInvocations, 1);
    });

    testWidgets('resolves resources via BuildContext', (tester) async {
      final element = RuntimeXamlElement(
        metadata: _spyMetadata,
        namespace: 'urn:test',
        directives: const [],
        directiveChildren: const [],
        properties: [
          RuntimeXamlProperty(
            metadata: _spyMetadata.properties['color']!,
            value: const RuntimeResourceValue(key: 'Accent', isDynamic: false),
          ),
        ],
        children: const [],
      );
      final vm = _FakeVm();
      final adapter = _FakeAdapter(vm);
      final factory = RuntimeWidgetFactory<_FakeVm>(
        {
          'SpyWidget': _buildSpyWidget,
        },
      );
      final dictionary = ResourceDictionary()..set('Accent', Colors.pink);

      await tester.pumpWidget(
        MaterialApp(
          home: ResourceScope(
            dictionary: dictionary,
            child: Builder(
              builder: (context) => factory.build(
                element,
                context,
                vm,
                adapter,
              ),
            ),
          ),
        ),
      );

      expect(_SpyWidget.lastColor, Colors.pink);
    });
  });
}

final _spyMetadata = WidgetMetadata(
  tagName: 'SpyWidget',
  dartClass: '_SpyWidget',
  importUri: 'package:seven_gui_app/test/runtime_widget_factory_test.dart',
  properties: {
    'onPressed': const PropertyMetadata(
      name: 'onPressed',
      type: 'VoidCallback',
    ),
    'color': const PropertyMetadata(
      name: 'color',
      type: 'Color',
    ),
  },
);

Widget _buildSpyWidget(RuntimeBuildContext context) {
  final handler = context.value<VoidCallback>('onPressed');
  final color = context.value<Color>('color');
  return _SpyWidget(handler: handler, color: color);
}

class _FakeVm {}

class _FakeAdapter extends ViewModelAdapter<_FakeVm> {
  _FakeAdapter(_FakeVm vm) : super(vm);

  int commandInvocations = 0;

  @override
  T getValue<T>(String path) {
    throw BindingRuntimeException('No binding for $path');
  }

  @override
  VoidCallback command(String name) {
    if (name == 'tap') {
      return () {
        commandInvocations++;
      };
    }
    return super.command(name);
  }
}

class _SpyWidget extends StatelessWidget {
  const _SpyWidget({this.handler, this.color});

  final VoidCallback? handler;
  final Color? color;

  static VoidCallback? lastHandler;
  static Color? lastColor;

  @override
  Widget build(BuildContext context) {
    lastHandler = handler;
    lastColor = color;
    return const SizedBox.shrink();
  }
}
