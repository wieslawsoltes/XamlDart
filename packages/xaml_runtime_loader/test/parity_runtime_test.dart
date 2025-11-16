import 'package:dart2xaml/dart2xaml.dart'
    show WidgetRegistry, WidgetMetadata, PropertyMetadata;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/runtime_xaml_widget.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

const _registryJson = '''
{
  "namespaces": [
    { "prefix": "", "uri": "urn:flutter", "package": "package:flutter/widgets.dart" }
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
        "children": { "name": "children", "type": "List<Widget>", "isList": true, "isChildProperty": true }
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

const _runtimeParityXaml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:DataType="_ParityVm" x:AdapterSignature="runtime-parity-test">
  <Scaffold>
    <Scaffold.appBar>
      <AppBar>
        <AppBar.actions>
          <ElevatedButton x:Name="RefreshButton" onPressed="{wire method=refresh}">
            <Text data="{bind path=title}" />
          </ElevatedButton>
        </AppBar.actions>
      </AppBar>
    </Scaffold.appBar>
    <Scaffold.body>
      <Column>
        <Text data="{res key=AccentGreeting}" />
        <Text data="{bind path=detailText}" />
      </Column>
    </Scaffold.body>
  </Scaffold>
</Page>
''';

const _parityHandshake = BindingAdapterHandshake<_ParityVm>(
  dataType: '_ParityVm',
  signature: 'runtime-parity-test',
);

final Map<String, RuntimeWidgetBuilder> _parityBuilders =
    <String, RuntimeWidgetBuilder>{
  WidgetRegistry.qualifiedName('urn:flutter', 'Page'): (context) {
    return FxPage(child: context.child('child'));
  },
  WidgetRegistry.qualifiedName('urn:flutter', 'Scaffold'): (context) {
    final appBar = context.child('appBar');
    final body = context.child('body');
    return Scaffold(
      appBar: appBar is PreferredSizeWidget ? appBar : null,
      body: body,
    );
  },
  WidgetRegistry.qualifiedName('urn:flutter', 'AppBar'): (context) {
    return AppBar(
      title: context.child('title'),
      actions: context.children('actions'),
    );
  },
  WidgetRegistry.qualifiedName('urn:flutter', 'Column'): (context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: context.children('children'),
    );
  },
  WidgetRegistry.qualifiedName('urn:flutter', 'Text'): (context) {
    return Text(context.requireValue<String>('data'));
  },
  WidgetRegistry.qualifiedName('urn:flutter', 'ElevatedButton'): (context) {
    return ElevatedButton(
      onPressed: context.value<VoidCallback>('onPressed'),
      child: context.child('child'),
    );
  },
};

void main() {
  testWidgets('runtime loader renders bindings, wires, and resources',
      (tester) async {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(_parityHandshake, () => const _ParityAdapter());
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => _runtimeParityXaml,
    );
    final factory = RuntimeWidgetFactory<_ParityVm>(_parityBuilders);
    final vm = _ParityVm();
    final resources = ResourceDictionary()..set('AccentGreeting', 'Welcome!');

    await tester.pumpWidget(
      MaterialApp(
        home: ResourceScope(
          dictionary: resources,
          child: RuntimeXamlWidget<_ParityVm>(
            loader: loader,
            factory: factory,
            adapterRegistry: adapterRegistry,
            assetPath: 'memory://parity.xaml',
            vm: vm,
            placeholder: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Refresh data'), findsOneWidget);
    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Loading details...'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Refresh data'));
    await tester.pump();
    expect(vm.refreshCount, 1);
  });

  testWidgets('runtime resources apply scoped dictionaries', (tester) async {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx">
  <Page.child>
    <Text data="{res key=Greeting}">
      <x:Resources>
        <x:Resource key="Greeting" value="Hello runtime" />
      </x:Resources>
    </Text>
  </Page.child>
</Page>
''';
    final document = parser.parse(xml);
    final vm = _ParityVm();
    final adapter = const _ParityAdapter();
    final factory = RuntimeWidgetFactory<_ParityVm>(_parityBuilders);

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_ParityVm>(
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

    expect(find.text('Hello runtime'), findsOneWidget);
  });

  testWidgets('visual states update properties from triggers', (tester) async {
    final registry = WidgetRegistry({
      'Text': WidgetMetadata(
        tagName: 'Text',
        dartClass: 'Text',
        importUri: 'package:flutter/widgets.dart',
        properties: const {
          'data': PropertyMetadata(name: 'data', type: 'String', required: true),
        },
      ),
    });
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Text xmlns="urn:flutter" xmlns:x="urn:fx" data="Status">
  <x:VisualStates initial="normal">
    <x:VisualState name="normal">
      <x:Setter property="data" value="Normal" />
    </x:VisualState>
    <x:VisualState name="alert">
      <x:Setter property="data" value="Alert" />
    </x:VisualState>
  </x:VisualStates>
  <x:Triggers>
    <x:Trigger state="alert" binding="{bind path=highlighted}" />
  </x:Triggers>
</Text>
''';
    final document = parser.parse(xml);
    final builders = <String, RuntimeWidgetBuilder>{
      WidgetRegistry.qualifiedName('urn:flutter', 'Text'): (context) {
        final data = context.requireValue<String>('data');
        return Text(data);
      },
    };
    final factory = RuntimeWidgetFactory<_VisualStateVm>(builders);
    final vm = _VisualStateVm();
    final adapter = const _VisualStateAdapter();

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_VisualStateVm>(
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

    await tester.pump();

    expect(find.text('Normal'), findsOneWidget);

    vm.highlighted.value = true;
    await tester.pump();

    expect(find.text('Alert'), findsOneWidget);
  });

  testWidgets('directive elements wrap widgets via XamlIf', (tester) async {
    final textMetadata = WidgetMetadata(
      tagName: 'Text',
      dartClass: 'Text',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'data': PropertyMetadata(name: 'data', type: 'String', required: true),
      },
    );
    final columnMetadata = WidgetMetadata(
      tagName: 'Column',
      dartClass: 'Column',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'children': PropertyMetadata(
          name: 'children',
          type: 'List<Widget>',
          isList: true,
          isChildProperty: true,
        ),
      },
    );
    final directiveChild = RuntimeXamlElement(
      metadata: textMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: const [],
      properties: const [
        RuntimeXamlProperty(
          metadata: PropertyMetadata(
            name: 'data',
            type: 'String',
            required: true,
          ),
          value: RuntimeLiteralValue(
            value: 'Details',
            expression: 'Details',
            isConst: true,
          ),
        ),
      ],
      attachedProperties: const [],
      children: const [],
    );
    final elseChild = RuntimeXamlElement(
      metadata: textMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: const [],
      properties: const [
        RuntimeXamlProperty(
          metadata: PropertyMetadata(
            name: 'data',
            type: 'String',
            required: true,
          ),
          value: RuntimeLiteralValue(
            value: 'Fallback',
            expression: 'Fallback',
            isConst: true,
          ),
        ),
      ],
      attachedProperties: const [],
      children: const [],
    );
    final element = RuntimeXamlElement(
      metadata: columnMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: [
        RuntimeDirectiveElement(
          name: 'If',
          properties: const {'test': '{bind path=showDetails}'},
          directiveChildren: const [],
          elementChildren: [directiveChild],
        ),
        RuntimeDirectiveElement(
          name: 'Else',
          properties: const {},
          directiveChildren: const [],
          elementChildren: [elseChild],
        ),
      ],
      properties: const [],
      attachedProperties: const [],
      children: const [],
    );
    final vm = _ParityVm()..showDetails.value = false;
    final adapter = const _ParityAdapter();
    final factory = RuntimeWidgetFactory<_ParityVm>({
      WidgetRegistry.qualifiedName('urn:test', 'Column'): (context) {
        return Column(children: context.children('children'));
      },
      WidgetRegistry.qualifiedName('urn:test', 'Text'): (context) {
        return Text(context.requireValue<String>('data'));
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_ParityVm>(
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

    final xamlIfWidget = tester.widget<XamlIf>(find.byType(XamlIf));
    expect(xamlIfWidget.test, isFalse);
    expect(find.text('Fallback'), findsOneWidget);
    expect(find.text('Details'), findsNothing);

    vm.showDetails.value = true;
    await tester.pump();
    expect(find.text('Details'), findsOneWidget);
  });

  testWidgets('directive elements append to existing child lists',
      (tester) async {
    final textMetadata = WidgetMetadata(
      tagName: 'Text',
      dartClass: 'Text',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'data': PropertyMetadata(name: 'data', type: 'String'),
      },
    );
    final columnMetadata = WidgetMetadata(
      tagName: 'Column',
      dartClass: 'Column',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'children': PropertyMetadata(
          name: 'children',
          type: 'List<Widget>',
          isList: true,
          isChildProperty: true,
        ),
      },
    );
    final staticChild = RuntimeXamlChild(
      propertyName: null,
      element: RuntimeXamlElement(
        metadata: textMetadata,
        namespace: 'urn:test',
        directives: const [],
        directiveChildren: const [],
        properties: const [
          RuntimeXamlProperty(
            metadata: PropertyMetadata(name: 'data', type: 'String'),
            value: RuntimeLiteralValue(
              value: 'Static',
              expression: 'Static',
              isConst: true,
            ),
          ),
        ],
        attachedProperties: const [],
        children: const [],
      ),
    );
    final dynamicChild = RuntimeXamlElement(
      metadata: textMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: const [],
      properties: const [
        RuntimeXamlProperty(
          metadata: PropertyMetadata(name: 'data', type: 'String'),
          value: RuntimeLiteralValue(
            value: 'Dynamic',
            expression: 'Dynamic',
            isConst: true,
          ),
        ),
      ],
      attachedProperties: const [],
      children: const [],
    );
    final element = RuntimeXamlElement(
      metadata: columnMetadata,
      namespace: 'urn:test',
      directives: const [],
      directiveChildren: [
        RuntimeDirectiveElement(
          name: 'If',
          properties: const {'test': '{bind path=showDetails}'},
          directiveChildren: const [],
          elementChildren: [dynamicChild],
        ),
      ],
      properties: const [],
      attachedProperties: const [],
      children: [staticChild],
    );
    final vm = _ParityVm()..showDetails.value = true;
    final adapter = const _ParityAdapter();
    final factory = RuntimeWidgetFactory<_ParityVm>({
      WidgetRegistry.qualifiedName('urn:test', 'Column'): (context) {
        return Column(children: context.children('children'));
      },
      WidgetRegistry.qualifiedName('urn:test', 'Text'): (context) {
        return Text(context.requireValue<String>('data'));
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_ParityVm>(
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

    final column = tester.widget<Column>(find.byType(Column));
    expect(column.children.length, 2);
    expect(find.text('Static'), findsOneWidget);
    expect(find.byType(XamlIf), findsOneWidget);
    expect(find.text('Dynamic'), findsOneWidget);
  });

  test('parser captures attached property assignments', () {
    const source = '''
<Column xmlns="urn:flutter">
  <Text Grid.Row="5" />
</Column>
''';
    final registry = WidgetRegistry({
      'Column': WidgetMetadata(
        tagName: 'Column',
        dartClass: 'Column',
        importUri: 'package:flutter/widgets.dart',
        properties: const {
          'children': PropertyMetadata(
            name: 'children',
            type: 'List<Widget>',
            isList: true,
            isChildProperty: true,
          ),
        },
      ),
      'Text': WidgetMetadata(
        tagName: 'Text',
        dartClass: 'Text',
        importUri: 'package:flutter/widgets.dart',
        properties: const {
          'data': PropertyMetadata(name: 'data', type: 'String'),
        },
      ),
      'Grid': WidgetMetadata(
        tagName: 'Grid',
        dartClass: 'Grid',
        importUri: 'package:flutter/widgets.dart',
        properties: const {},
        attachedProperties: const {
          'Row': PropertyMetadata(name: 'row', type: 'int'),
        },
      ),
    });
    final parser = RuntimeXamlParser(registry: registry);
    final document = parser.parse(source);
    final textElement = document.root.children.first.element;
    expect(textElement.attachedProperties, hasLength(1));
    final attached = textElement.attachedProperties.first;
    expect(attached.owner.tagName, 'Grid');
    expect(attached.metadata.name, 'row');
    expect(attached.value, isA<RuntimeLiteralValue>());
    final literal = attached.value as RuntimeLiteralValue;
    expect(literal.value, 5);
    expect(literal.expression, '5');
  });
}

class _ParityVm {
  final ValueNotifier<String> title = ValueNotifier<String>('Refresh data');
  final ValueNotifier<String> detailText =
      ValueNotifier<String>('Loading details...');
  final ValueNotifier<bool> showDetails = ValueNotifier<bool>(true);
  int refreshCount = 0;
}

class _ParityAdapter extends BindingAdapter<_ParityVm> {
  const _ParityAdapter();

  @override
  BindingAdapterHandshake<_ParityVm>? get runtimeHandshake => _parityHandshake;

  @override
  ValueListenable<T>? bindingListenable<T>(_ParityVm vm, String path) {
    switch (path) {
      case 'title':
        return vm.title as ValueListenable<T>;
      case 'detailText':
        return vm.detailText as ValueListenable<T>;
      case 'showDetails':
        return vm.showDetails as ValueListenable<T>;
    }
    return null;
  }

  @override
  T? getValue<T>(_ParityVm vm, String path) {
    switch (path) {
      case 'title':
        return vm.title.value as T;
      case 'detailText':
        return vm.detailText.value as T;
      case 'showDetails':
        return vm.showDetails.value as T;
    }
    return super.getValue<T>(vm, path);
  }

  @override
  Command? command(_ParityVm vm, String name) {
    if (name == 'refresh') {
      return Command(() {
        vm.refreshCount++;
      });
    }
    return super.command(vm, name);
  }
}

class _VisualStateVm {
  final ValueNotifier<Object?> highlighted = ValueNotifier<Object?>(false);
}

class _VisualStateAdapter extends BindingAdapter<_VisualStateVm> {
  const _VisualStateAdapter();

  @override
  BindingAdapterHandshake<_VisualStateVm>? get runtimeHandshake => null;

  @override
  ValueListenable<T>? bindingListenable<T>(_VisualStateVm vm, String path) {
    if (path == 'highlighted') {
      return vm.highlighted as ValueListenable<T>;
    }
    return null;
  }

  @override
  T? getValue<T>(_VisualStateVm vm, String path) {
    if (path == 'highlighted') {
      return vm.highlighted.value as T;
    }
    return null;
  }
}
