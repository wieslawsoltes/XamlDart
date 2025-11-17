import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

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
        "children": { "name": "children", "type": "List<Widget>", "isList": true, "isChildProperty": true }
      }
    },
    {
      "tag": "Text",
      "class": "Text",
      "import": "package:flutter/widgets.dart",
      "constFriendly": true,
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

const _parityXaml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="ui/DashboardPage" x:DataType="package:app/viewmodels/dashboard_vm.dart#DashboardVm">
  <x:Resources>
    <x:Resource key="AccentGreeting" value="{val 'Welcome!'}" />
  </x:Resources>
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
        <x:If test="{bind path=showDetails}">
          <Text data="{bind path=detailText}" />
        </x:If>
      </Column>
    </Scaffold.body>
  </Scaffold>
</Page>
''';

void main() {
  final registry = WidgetRegistry.fromJson(_registryJson);
  final parser = XamlParser();

  group('parity pipeline', () {
    late XamlDocument document;

    setUp(() {
      document = parser.parse(_parityXaml);
    });

    test('parser captures namespaces, directives, and property elements', () {
      final root = document.root;
      expect(root.namespaceUri, 'urn:flutter');
      final classDirective = root.directives
          .firstWhere((directive) => directive.name == 'Class');
      expect(classDirective.value, isA<LiteralValue>());

      final resourcesDirective = root.children
          .whereType<ElementNode>()
          .firstWhere((node) => node.isDirective && node.name == 'Resources');
      final resourceEntry = resourcesDirective.children
          .whereType<ElementNode>()
          .firstWhere((node) => node.name == 'Resource');
      expect(
        resourceEntry.properties.map((prop) => prop.name),
        contains('value'),
      );

      final scaffold = root.children
          .whereType<ElementNode>()
          .firstWhere((node) => node.name == 'Scaffold');
      expect(scaffold.propertyElements.length, 2);
      final appBarElement = scaffold.propertyElements
          .firstWhere((element) => element.name == 'appBar');
      final appBar = appBarElement.children.whereType<ElementNode>().single;
      final actionsElement = appBar.propertyElements
          .firstWhere((element) => element.name == 'actions');
      expect(actionsElement.children.whereType<ElementNode>(), hasLength(1));

      final bodyElement = scaffold.propertyElements
          .firstWhere((element) => element.name == 'body');
      final column = bodyElement.children.whereType<ElementNode>().single;
      final directiveNodes =
          column.children.whereType<ElementNode>().where((node) => node.isDirective);
      expect(directiveNodes.map((node) => node.name), contains('If'));
      final textNodes = column.children
          .whereType<ElementNode>()
          .where((node) => !node.isDirective);
      expect(textNodes.map((node) => node.name), contains('Text'));
    });

    test('binding analyzer lowers resources, child slots, and bindings', () {
      final analyzer = BindingAnalyzer(registry: registry);
      final analyzed = analyzer.analyze(document);
      final root = analyzed.root;
      expect(root.metadata.tagName, 'Page');
      expect(root.resources, hasLength(1));
      final resource = root.resources.first;
      expect(resource.key, 'AccentGreeting');
      expect(resource.value, isA<LiteralPropertyValue>());

      final scaffold = root.children.single;
      final appBarProp = scaffold.properties
          .firstWhere((prop) => prop.metadata.name == 'appBar');
      expect(appBarProp.value, isA<ElementPropertyValue>());
      final appBar =
          (appBarProp.value as ElementPropertyValue).element;
      final actionsProp = appBar.properties
          .firstWhere((prop) => prop.metadata.name == 'actions');
      expect(actionsProp.value, isA<ElementListPropertyValue>());

      final bodyProp = scaffold.properties
          .firstWhere((prop) => prop.metadata.name == 'body');
      final column =
          (bodyProp.value as ElementPropertyValue).element;
      expect(column.children.length, 2);
      final firstText = column.children.first;
      final dataProp = firstText.properties.first;
      expect(dataProp.value, isA<ResourcePropertyValue>());
      final conditional = column.children.last;
      expect(conditional.metadata.dartClass, 'XamlIf');
      final conditionalProps = conditional.properties;
      final testProp = conditionalProps
          .firstWhere((prop) => prop.metadata.name == 'test');
      expect(testProp.value, isA<BindingPropertyValue>());

      final bindings = analyzed.bindings.map((usage) => usage.binding.path);
      expect(bindings, containsAll(['title', 'showDetails', 'detailText']));
    });

    test('emitter wraps tree with binding and resource scopes', () {
      final analyzer = BindingAnalyzer(registry: registry);
      final analyzed = analyzer.analyze(document);
      final emitter = DartEmitter();
      final result = emitter.emitWidget(analyzed);
      final code = result.code;

      expect(code, contains('class UiDashboardPage extends StatelessWidget'));
      expect(code, contains('ResourceScope('));
      expect(code, contains("dictionary.set('AccentGreeting'"));
      expect(code, contains('Scaffold('));
      expect(code, contains('appBar:'));
      expect(
        code,
        contains(
          "xamlBind<String>(context, vm, const BindingRequest(path: 'title'))",
        ),
      );
      expect(
        code,
        contains(
          "xamlCommand(context, vm, 'refresh').asCallback()",
        ),
      );
    });
  });
}
