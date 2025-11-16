# XamlDart Feature Matrix

## Parsing & Codegen
- Flutter-first XAML dialect with `xmlns:x` directives (`x:Class`, `x:DataType`, `x:Name`, `x:If`, `x:For`).
- `dart2xaml` parses XAML into an AST, performs property coercion ({val}, enums, EdgeInsets, Colors).
- Binding analyzer resolves `{bind}`, `{wire}`, `{res}`, namespace directives, and template contexts (item/index aliases within templates).
- Dart emitter produces const-friendly widgets, auto-injects `Key` for `x:Name`, and emits closures for template builders.

## Runtime (`xaml_runtime`)
- `BindingScope` + adapters (`BindingProviderAdapter`) for ChangeNotifier/ValueListenable VMs.
- `ResourceScope` / `ResourceDictionary` powering `{StaticResource}`/`{DynamicResource}` with cascading dictionaries, Theme fallbacks, and `xamlResource` lookups.
- Control-flow & templating helpers: `XamlIf`, `XamlFor`, `XamlItemsControl`, `XamlDataTemplate` with optional caching.
- Command helpers with `Command`/`CommandBuilder` glue together execute callbacks and `ValueListenable<bool>` enablement.
- Routed-event utilities built on `Notification` (`RoutedEvent`, `RoutedEventListener`, `raiseRoutedEvent`) for light-weight bubbling semantics.
- Visual-state utilities (`VisualStateBuilder`, `VisualState`, `VisualStateTrigger`, `VisualStateProperty`) drive trigger-based style deltas with tween factories + AnimationController orchestration.
- Analyzer/emitter understand `<x:VisualStates>` trees and `{Trigger ...}` markup so declarative triggers compile into the runtime visual-state system without manual glue.
- Runtime loader components (`RuntimeXamlParser`, `RuntimeXamlLoader`, adapter registry) enable asset/String loading with handshake validation and caching (see `docs/runtime-loader.md`).
- Binding helpers `xamlBind`, `xamlResource`, and template locals (`item`, `index`, aliasing supported).

## Binding System Overview
- Bindings resolve against the current VM context (from `BindingScope`).
- `{bind path=Foo}` maps to `xamlBind<T>(context, vm, 'Foo')`, where `T` is inferred from widget metadata.
- Template bindings (`item`, `index`) are detected during analysis; the emitter generates builder closures that receive `item`/`index` arguments.
- `{wire method=Action}` maps to VM methods (or closures) and is emitted as `vm.Action` or `() => vm.Action(args)`.
- `{res key=Name}` resolves through `ResourceScope` (`xamlResource`).

## Tooling
- build_runner builder (`dart2xaml|xaml_builder`) converts `.xaml` → `.xaml.dart` on watch/build.
- CLI (`dart run dart2xaml`) for AST dumping / single-shot compilation.

## Sample (`examples/7gui_app`)
- Flutter app using generated widgets and runtime wrappers.
- Includes Counter, Temperature Converter, and Timer 7GUIs tasks selectable from the demo list.
- Demonstrates bindings, commands, `x:If`, `x:For`, resource scopes, and build_runner integration.

## Usage Examples
### Widget layout
```xml
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="ui/SamplePage">
  <Column>
    <Text data="{bind path=title}" />
    <Row>
      <ElevatedButton onPressed="{wire method=increment}" child="{val const Text('+')}" />
      <ElevatedButton onPressed="{wire method=decrement}" child="{val const Text('-')}" />
    </Row>
  </Column>
</Page>
```

### `x:If`
```xml
<x:If test="{bind path=hasCount}">
  <Text data="Count is positive" />
</x:If>
```
Generates:
```dart
XamlIf(
  test: xamlBind<bool>(context, vm, 'hasCount'),
  child: const FxText(data: 'Count is positive'),
)
```

### `x:For` & Lists
```xml
<x:For items="{bind path=history}" as="entry" index="i">
  <Row>
    <Text data="{bind path=i}" />
    <Text data="{bind path=entry}" />
  </Row>
</x:For>
```
Generates:
```dart
XamlFor(
  items: xamlBind<Iterable<dynamic>>(context, vm, 'history'),
  builder: (context, entry, i) {
    return Row(children: [
      Text('$i'),
      Text('$entry'),
    ]);
  },
)
```

### Binding Scope in Flutter
```dart
BindingScope(
  vm: vm,
  adapter: const BindingProviderAdapter<CounterVM>(),
  child: ResourceScope(
    dictionary: ResourceDictionary(),
    child: UiCounterPage(vm: vm),
  ),
);
```
