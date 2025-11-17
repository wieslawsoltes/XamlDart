import 'dart:convert';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:dart2xaml/src/builder.dart';
import 'package:test/test.dart';

const _registryJson = '''
{
  "namespaces": [
    {
      "prefix": "",
      "uri": "urn:flutter",
      "package": "package:flutter/widgets.dart"
    }
  ],
  "widgets": [
    {
      "tag": "Column",
      "class": "Column",
      "import": "package:flutter/widgets.dart",
      "constFriendly": true,
      "properties": {
        "children": { "name": "children", "type": "List<Widget>", "isList": true }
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
    }
  ]
}
''';

void main() {
  test('xaml builder generates dart file', () async {
    final builder = xamlBuilder(
      BuilderOptions({'registry': 'assets/registry/flutter_core.json'}),
    );

    await testBuilder(
      builder,
      {
        'a|lib/sample.xaml': '<Column xmlns="urn:flutter"><Text data="Hello" /></Column>',
        'a|assets/registry/flutter_core.json': _registryJson,
      },
      outputs: {
        'a|lib/sample.xaml.dart': predicate<List<int>>(
          (bytes) => utf8.decode(bytes).contains('Widget buildSample'),
          'contains generated widget builder',
        ),
        'a|lib/sample.xaml.dart.map': predicate<List<int>>(
          (bytes) => utf8.decode(bytes).contains('"mappings"'),
          'contains generated source map json',
        ),
      },
    );
  });

  test('xaml builder emits adapter when x:DataType and bindings exist', () async {
    final builder = xamlBuilder(
      BuilderOptions({'registry': 'assets/registry/flutter_core.json'}),
    );

    await testBuilder(
      builder,
      {
        'a|lib/sample.xaml': '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx" x:DataType="package:a/vm.dart#CounterVM">
  <Text data="{bind path=count}" />
</Column>
''',
        'a|assets/registry/flutter_core.json': _registryJson,
      },
      outputs: {
        'a|lib/sample.xaml.dart': anything,
        'a|lib/sample.xaml.adapter.dart': predicate<List<int>>(
          (bytes) => utf8.decode(bytes).contains('class CounterVMBindingAdapter'),
          'contains generated adapter class',
        ),
        'a|lib/sample.xaml.dart.map': predicate<List<int>>(
          (bytes) => utf8.decode(bytes).contains('"mappings"'),
          'contains generated source map json',
        ),
      },
    );
  });
}
