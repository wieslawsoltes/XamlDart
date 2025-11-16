# Flutter-First XAML Dialect

This document pins down the syntax and semantic rules for the XamlDart dialect so that compile-time (`dart2xaml`) and runtime loaders behave consistently. The dialect purposely mirrors Flutter class/property names, while reusing XAML conveniences such as markup extensions and directives.

## Namespaces

* Default namespace (`xmlns="urn:flutter"`) points to Flutter core/Material widgets.
* `xmlns:x="urn:fx"` exposes meta directives and compile-time hints:
  * `x:Class` – generated Dart symbol to emit (`pages/CounterPage`).
  * `x:DataType` – ViewModel type (`package:app/viewmodels/counter_vm.dart#CounterVM`).
  * `x:Name` – emitted as `Key` + binding hook.
  * `x:If`, `x:Else`, `x:For` – control-flow directives.
  * `x:Key` – resource identifiers when defining dictionaries.
* Package namespaces use `xmlns:pkg="package:some_package"` to resolve third-party widgets when name collisions occur.

## Elements and Properties

* Element names map 1:1 with Dart class names (e.g., `<Scaffold>`, `<Row>`, `<LayoutGrid>`).
* Properties are declared using Flutter parameter names (e.g., `padding`, `onPressed`).
* Nested property elements (`<Row.mainAxisAlignment>`) are allowed when a property expects a child widget/value type.
* Attached-style properties (e.g., `Grid.row`) are declared as attributes; the registry tells the generator which layout adapter consumes them.

## Markup Extensions

All markup extensions use `{keyword ...}` syntax with space-separated key/value pairs or positionals.

### `{bind}`

```xaml
<Text data="{bind path=count mode=OneWay target=widget}" />
```

Supported arguments:

| Argument | Required | Description |
| --- | --- | --- |
| `path` | Yes | Dot path relative to the ViewModel or a named source. |
| `mode` | No | `OneWay`, `TwoWay`, `OneTime`, `OneWayToSource`. Defaults to `OneWay`. |
| `source` | No | Alternate binding source identifier (e.g., element name, resource). |
| `target` | No | Non-default binding target (e.g., `controller.text`). |
| `converter`/`converterParameter` | No | Converter identifier + parameter literal. |

### `{wire}`

Binds events to ViewModel methods or top-level functions.

```xaml
<ElevatedButton onPressed="{wire method=increment}" />
```

Optional `args="foo,bar"` passes literal arguments.

### `{res}`

Resolves resources defined in dictionaries or Theme extensions.

```xaml
<Text style="{res key=TitleText}" />
```

Use `mode=dynamic` for DynamicResource semantics (runtime recompute).

### `{val}`

Inline Dart expressions compiled into const/final values when possible.

```xaml
<Padding padding="{val EdgeInsets.symmetric(horizontal: 16)}">
```

Expressions without `context` references are treated as `const` friendly.

### `{anim}`

Declares storyboard-style animations compiled into tweens/controllers. Placeholder arguments include `target`, `property`, `duration`, `curve`, and `keyframes`. Detailed timeline specs will be finalized during Phase 5.

## Directives

* `x:If` – wraps the element’s children in a generated conditional builder listening to the provided binding/expression.
* `x:Else` – sibling fallback when the previous `x:If` evaluates to false.
* `x:For` – translates into builder loops (`items="{bind path=Items}" as="item" index="idx"`).
* `x:DataType` – ensures strongly typed VM access in generated Dart; specify as `package:uri/to_vm.dart#TypeName`.
* `x:Name` – used for resource lookup, binding element references, and DevTools keys.

## Control Flow Examples

```xaml
<x:If test="{bind path=showEmail}">
  <Row>
    <Text data="Email" />
    <Expanded>
      <TextField controller="{bind path=emailController mode=TwoWay}" />
    </Expanded>
  </Row>
</x:If>
<x:Else>
  <Text data="Email hidden" />
</x:Else>

<x:For items="{bind path=contacts}" as="contact">
  <ListTile title="{bind path=contact.name}" />
</x:For>
```

## Document Structure

* Each `.xaml` file has exactly one root element (Page/Application/Control).
* `x:Class` is optional; when omitted, `dart2xaml` emits a function returning a widget.
* Resources declared at the root produce generated resource dictionaries.
* Child elements map to constructor `child`/`children` parameters using registry metadata (e.g., `<Row>` auto-maps child list to `children`).

## Error Handling Expectations

* Unknown tags/properties produce compile-time diagnostics via `dart2xaml` referencing the `XamlLocation` captured by the parser.
* Binding paths are validated against generated ViewModel adapters; invalid paths fail compilation.
* Markup extension arguments follow `key=value` pairs; invalid tokens surface as parser warnings.

## Compatibility With Runtime Loader

* Runtime loader consumes the same markup/namespace rules but resolves bindings via generated `BindingAdapter`s to avoid reflection.
* Control flow directives compile into runtime helpers to reduce duplication between compile-time and runtime paths.

## Flutter API Integration

### Data & State Patterns

* **ValueListenable** – `{bind}` defaults to ValueListenable wiring when the ViewModel exposes `ValueNotifier<T>` fields. `mode=TwoWay` requires the VM to expose controllers or setter methods; generated code subscribes via `ValueListenableBuilder`.
* **ChangeNotifier** – When the VM itself mixes in `ChangeNotifier`, `{bind}` without a `target` listens to the VM instance and rebuilds derived getters (`title`, `showEmail`) through `AnimatedBuilder`.
* **Signals/Riverpod (future)** – Bindings target the generic `BindingSource` interface so adapters for Riverpod or Signals packages can be added without changing markup.

### Resources & Theming

* `{res key=PrimaryColor}` resolves to the nearest resource dictionary; when not found, it falls back to `Theme.of(context)` or registered `ThemeExtension` instances.
* `mode=dynamic` uses `InheritedWidget` listeners so updates to `Theme` or runtime resource dictionaries trigger widget rebuilds, mirroring `DynamicResource`.
* Theme scoping can be expressed with `<Theme data="{val ThemeData(...)}">` wrappers or by referencing `ThemeExtensions` (e.g., `{res key=DashboardTheme.Title}`).

### Navigator 2.0 & Routing

* Navigation helpers are exposed via `<Router>`/`<Navigator>` tags with properties that map to Navigator 2.0 APIs (`pages`, `onPopPage`). `{wire}` handles callbacks such as `onGenerateRoute`.
* For apps using `go_router`, register the package namespace and use `<GoRouter>` tags; `dart2xaml` treats them like any widget while still allowing bindings to route params.

### Material & Cupertino Widgets

* Because tags map directly to Flutter classes, Material components (`ElevatedButton`, `Card`, `NavigationRail`) and Cupertino widgets share the same attribute semantics as their Dart counterparts.
* Widget registry metadata marks which constructors support const usage so generated code maximizes const folding for Material/Cupertino trees without extra instructions from authors.

---

This spec fulfills Phase 1.1 of the implementation plan and will evolve as additional features (animations, navigation) graduate into later phases.
