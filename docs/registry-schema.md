# Widget Registry Schema

The widget registry is a versioned JSON/YAML description that tells `dart2xaml` and the runtime loader how to translate XAML tags/attributes into concrete Flutter widgets. This schema definition satisfies Phase 1.2 of the implementation plan.

## File Structure

```json
{
  "$schema": "https://xamldart.dev/schema/widget-registry.schema.json",
  "version": 1,
  "namespaces": [
    {
      "prefix": "",
      "uri": "urn:flutter",
      "package": "package:flutter/material.dart"
    },
    {
      "prefix": "x",
      "uri": "urn:fx",
      "package": "package:xaml_runtime/runtime.dart"
    }
  ],
  "widgets": [
    { /* WidgetMetadata */ }
  ]
}
```

## Widget Metadata

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `tag` | string | ✔︎ | XAML element tag (e.g., `Scaffold`). |
| `class` | string | ✔︎ | Fully qualified Dart class name (e.g., `Scaffold`). |
| `import` | string | ✔︎ | Library import to access the class (e.g., `package:flutter/material.dart`). |
| `constFriendly` | bool | ✖ | Marks widgets that can be emitted as `const`. |
| `canAcceptChildren` | bool | ✖ | When false, generator disallows nested elements. |
| `properties` | object | ✖ | Map of property name → metadata entries (see below). |

### Property Metadata

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `name` | string | ✔︎ | Constructor parameter/property name. |
| `type` | string | ✔︎ | Dart type identifier (`EdgeInsets`, `Widget`, `List<Widget>`). |
| `required` | bool | ✖ | Whether the property must be specified. |
| `isList` | bool | ✖ | Marks parameters expecting collections. |
| `isChildProperty` | bool | ✖ | True for named child slots (e.g., `Scaffold.appBar`). |
| `supportsBinding` | bool | ✖ | False when property must be a literal/expression. |
| `supportsExpression` | bool | ✖ | False when property must be literal/binding only. |
| `converter` | string | ✖ | Named converter used to coerce strings into Dart values. |

### Attached Properties

`attachedProperties` follow the same map structure as `properties` but describe wrappers used for attached semantics such as `Grid.Row`. Each entry reuses `PropertyMetadata` plus the following optional fields:

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `attachedWrapperClass` | string | ✔︎ | Wrapper widget that receives the attached values (e.g., `GridPlacement`). |
| `attachedWrapperImport` | string | ✖ | Import that exposes the wrapper class so the emitter can add it to generated files. |
| `attachedChildParameter` | string | ✖ | Name of the wrapper parameter that accepts the child widget (`child` by default). |
| `attachedValueParameter` | string | ✖ | Name of the parameter the wrapper uses for the attached value (defaults to the property `name`). |

The compiler and runtime loader group attached assignments by their wrapper class, emit a single wrapper, and pass the resolved values as named arguments before handing the child widget to the wrapper.

## Example Entry

```json
{
  "tag": "Scaffold",
  "class": "Scaffold",
  "import": "package:flutter/material.dart",
  "constFriendly": false,
  "canAcceptChildren": false,
  "properties": {
    "appBar": {
      "name": "appBar",
      "type": "PreferredSizeWidget",
      "isChildProperty": true
    },
    "body": {
      "name": "body",
      "type": "Widget",
      "isChildProperty": true
    },
    "backgroundColor": {
      "name": "backgroundColor",
      "type": "Color",
      "supportsBinding": true,
      "supportsExpression": true
    }
  }
}
```

## Registry Consumption

* `WidgetRegistry.fromJson()` ingests the JSON file and builds strongly typed metadata objects for codegen/runtime.
* Registries can be merged (e.g., `flutter_core.json` + `layout_grid.json`) before code generation.
* The CLI takes `--registry path/to/registry.json` (coming soon) to allow per-project extension.

## Versioning Guidelines

* Increase `version` when the schema itself changes. Keep widget metadata updates backward compatible when possible.
* Provide migration notes when removing tags/properties or renaming imports.

This schema ensures both compile-time and runtime toolchains understand the Flutter-first XAML surface consistently.
