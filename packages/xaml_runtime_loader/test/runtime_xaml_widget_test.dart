import 'package:dart2xaml/dart2xaml.dart'
    show PropertyMetadata, WidgetMetadata, WidgetRegistry;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/runtime_xaml_widget.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

void main() {
  const registryJson =
      '{"namespaces":[{"prefix":"","uri":"urn:flutter","package":"package:flutter/widgets.dart"}],"widgets":[{"tag":"SpyWidget","class":"SpyWidget","import":"package:test/spy.dart","properties":{"data":{"name":"data","type":"String"}}}]}';

  testWidgets('RuntimeXamlWidget renders loader output', (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _handshake,
        () => const _FakeAdapter(),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async =>
          '<SpyWidget xmlns="urn:flutter" xmlns:x="urn:fx" x:DataType="_FakeVm" x:AdapterSignature="test" />',
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'): (_) =>
          const _SpyWidgetMarker(),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_FakeVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          assetPath: 'spy.xaml',
          vm: _FakeVm(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(_SpyWidgetMarker), findsOneWidget);
  });

  testWidgets('RuntimeXamlWidget surfaces loader errors', (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(_handshake, () => const _FakeAdapter());
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => throw StateError('asset missing'),
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'): (_) =>
          const _SpyWidgetMarker(),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_FakeVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          assetPath: 'spy_missing.xaml',
          vm: _FakeVm(),
          errorBuilder: (context, error) => Text('Error: $error'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Error:'), findsOneWidget);
  });

  testWidgets('RuntimeXamlWidget rebuilds when adapter listenable fires',
      (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _reactiveHandshake,
        () => const _ReactiveAdapter(),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async =>
          '<SpyWidget xmlns="urn:flutter" xmlns:x="urn:fx" x:DataType="_ReactiveVm" x:AdapterSignature="reactive" data="{bind path=label}" />',
    );
    final factory = RuntimeWidgetFactory<_ReactiveVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'):
          _buildReactiveSpy,
    });
    final vm = _ReactiveVm();

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_ReactiveVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          assetPath: 'reactive.xaml',
          vm: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('initial'), findsOneWidget);

    vm.label.value = 'updated';
    await tester.pump();

    expect(find.text('updated'), findsOneWidget);
  });

  testWidgets(
      'uses provided handshake when document omits adapter signature',
      (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _handshake,
        () => const _FakeAdapter(),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async =>
          '<SpyWidget xmlns="urn:flutter" xmlns:x="urn:fx" x:DataType="_FakeVm" />',
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'): (_) =>
          const _SpyWidgetMarker(),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_FakeVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          handshake: _handshake,
          assetPath: 'spy_missing_signature.xaml',
          vm: _FakeVm(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(_SpyWidgetMarker), findsOneWidget);
  });

  testWidgets('RuntimeWidgetFactory wraps named elements', (tester) async {
    final registry = WidgetRegistry({
      'Probe': WidgetMetadata(
        tagName: 'Probe',
        dartClass: '_SpyWidget',
        importUri: 'package:test/spy.dart',
      ),
    });
    const xml = '''
<Probe xmlns="urn:flutter" xmlns:x="urn:fx" x:Name="Source" />
''';
    final parser = RuntimeXamlParser(registry: registry);
    final document = parser.parse(xml);
    final vm = _FakeVm();
    final adapter = const _FakeAdapter();
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'Probe'): (_) {
        return const _SpyWidgetMarker();
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_FakeVm>(
          vm: vm,
          adapter: adapter,
          child: Builder(
            builder: (context) {
              return factory.build(
                document.root,
                context,
                vm,
                adapter,
              );
            },
          ),
        ),
      ),
    );

    expect(find.byType(XamlNamedElement), findsOneWidget);
  });

  testWidgets('RuntimeWidgetFactory applies attached properties',
      (tester) async {
    final probeMetadata = WidgetMetadata(
      tagName: 'Probe',
      dartClass: '_SpyWidget',
      importUri: 'package:test/spy.dart',
    );
    final gridMetadata = WidgetMetadata(
      tagName: 'Grid',
      dartClass: '_Grid',
      importUri: 'package:test/grid.dart',
      attachedProperties: const {
        'Row': PropertyMetadata(
          name: 'row',
          type: 'int',
          attachedWrapperClass: '_GridPlacement',
          attachedValueParameter: 'row',
        ),
        'Column': PropertyMetadata(
          name: 'column',
          type: 'int',
          attachedWrapperClass: '_GridPlacement',
          attachedValueParameter: 'column',
        ),
      },
    );
    final element = RuntimeXamlElement(
      metadata: probeMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: const [],
      properties: const [],
      attachedProperties: [
        RuntimeAttachedProperty(
          owner: gridMetadata,
          ownerNamespaceUri: 'urn:test',
          metadata: gridMetadata.attachedProperties['Row']!,
          value: const RuntimeLiteralValue(
            value: 3,
            expression: '3',
            isConst: true,
          ),
        ),
        RuntimeAttachedProperty(
          owner: gridMetadata,
          ownerNamespaceUri: 'urn:test',
          metadata: gridMetadata.attachedProperties['Column']!,
          value: const RuntimeLiteralValue(
            value: 5,
            expression: '5',
            isConst: true,
          ),
        ),
      ],
      children: const [],
    );
    final vm = _FakeVm();
    final adapter = const _FakeAdapter();
    _GridPlacement.lastRow = null;
    _GridPlacement.lastColumn = null;
    final factory = RuntimeWidgetFactory<_FakeVm>(
      {
        WidgetRegistry.qualifiedName('urn:test', 'Probe'): (_) =>
            const _SpyWidgetMarker(),
      },
      attachedPropertyBuilders: {
        '_GridPlacement': (context, child, properties) {
          final row = properties
              .firstWhere(
                (prop) => prop.property.metadata.name == 'row',
              )
              .value as int?;
          final column = properties
              .firstWhere(
                (prop) => prop.property.metadata.name == 'column',
              )
              .value as int?;
          return _GridPlacement(
            row: row,
            column: column,
            child: child,
          );
        },
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_FakeVm>(
          vm: vm,
          adapter: adapter,
          child: Builder(
            builder: (context) {
              return factory.build(
                element,
                context,
                vm,
                adapter,
              );
            },
          ),
        ),
      ),
    );

    expect(_GridPlacement.lastRow, 3);
    expect(_GridPlacement.lastColumn, 5);
  });

  testWidgets('RuntimeWidgetFactory resolves template properties into builders',
      (tester) async {
    final hostMetadata = WidgetMetadata(
      tagName: 'TemplateHost',
      dartClass: 'TemplateHost',
      importUri: 'package:test/template.dart',
      properties: const {
        'builder': PropertyMetadata(
          name: 'builder',
          type: 'XamlTemplateBuilder<dynamic>',
        ),
      },
    );
    final textMetadata = WidgetMetadata(
      tagName: 'Text',
      dartClass: 'Text',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'data': PropertyMetadata(name: 'data', type: 'String'),
      },
    );
    final registry = WidgetRegistry({
      'TemplateHost': hostMetadata,
      'Text': textMetadata,
    });
    const xml = '''
<TemplateHost xmlns="urn:flutter">
  <TemplateHost.builder as="person">
    <Text data="{bind path=person}" />
  </TemplateHost.builder>
</TemplateHost>
''';
    final parser = RuntimeXamlParser(registry: registry);
    final document = parser.parse(xml);
    final vm = _FakeVm();
    final adapter = const _FakeAdapter();
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'TemplateHost'): (context) {
        final template =
            context.requireValue<XamlTemplateBuilder<dynamic>>('builder');
        return Builder(
          builder: (innerContext) => template(innerContext, 'rendered', 2),
        );
      },
      WidgetRegistry.qualifiedName('urn:flutter', 'Text'): (context) {
        final text = context.requireValue<String>('data');
        return Text(text);
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_FakeVm>(
          vm: vm,
          adapter: adapter,
          child: Builder(
            builder: (context) {
              return factory.build(
                document.root,
                context,
                vm,
                adapter,
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('rendered'), findsOneWidget);
  });
}

const _handshake = BindingAdapterHandshake<_FakeVm>(
  dataType: '_FakeVm',
  signature: 'test',
);

const _reactiveHandshake = BindingAdapterHandshake<_ReactiveVm>(
  dataType: '_ReactiveVm',
  signature: 'reactive',
);

class _FakeVm {}

class _FakeAdapter extends BindingAdapter<_FakeVm> {
  const _FakeAdapter();

  @override
  BindingAdapterHandshake<_FakeVm>? get runtimeHandshake => _handshake;
}

class _SpyWidgetMarker extends StatelessWidget {
  const _SpyWidgetMarker();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 10, height: 10);
  }
}

class _GridPlacement extends StatelessWidget {
  const _GridPlacement({
    this.row,
    this.column,
    required this.child,
  });

  final int? row;
  final int? column;
  final Widget child;

  static int? lastRow;
  static int? lastColumn;

  @override
  Widget build(BuildContext context) {
    lastRow = row;
    lastColumn = column;
    return child;
  }
}

class _ReactiveVm {
  _ReactiveVm() : label = ValueNotifier<String>('initial');

  final ValueNotifier<String> label;
}

class _ReactiveAdapter extends BindingAdapter<_ReactiveVm> {
  const _ReactiveAdapter();

  @override
  BindingAdapterHandshake<_ReactiveVm>? get runtimeHandshake =>
      _reactiveHandshake;

  @override
  Listenable? listenable(_ReactiveVm vm) => vm.label;

  @override
  T? getValue<T>(_ReactiveVm vm, String path) {
    if (path == 'label') {
      return vm.label.value as T?;
    }
    return null;
  }
}

Widget _buildReactiveSpy(RuntimeBuildContext context) {
  final value = context.requireValue<String>('data');
  return Text(value);
}
