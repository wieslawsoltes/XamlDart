# XamlRuntime Integration Guide

`xaml_runtime` is the tiny glue layer that generated `*.xaml.dart` files lean on. It exposes the binding scope, resource dictionaries, command helpers, routed events, and visual-state primitives that let compile-time XAML feel declarative while still producing idiomatic Flutter widgets.

## Imports & Generated Files

Every generated widget includes:

```dart
import 'package:xaml_runtime/runtime.dart';
```

This single import pulls in all helpers. You rarely import the package yourself in UI code because the build output already does. When you hand-write runtime code (tests, adapters, manual scaffolding) you can cherry-pick helpers through the convenience exports:

```dart
import 'package:xaml_runtime/bindings.dart'; // BindingScope, xamlBind, Command, etc.
import 'package:xaml_runtime/resource_scope.dart'; // ResourceDictionary/Scope
```

## Bootstrapping Widgets with `BindingScope`

Generated functions expect a `BindingScope` above them that provides the active ViewModel plus the adapter that resolves binding paths:

```dart
class DemoHost<TVm extends ChangeNotifier> extends StatefulWidget { ... }

class _DemoHostState<TVm extends ChangeNotifier> extends State<DemoHost<TVm>> {
  late final TVm vm = widget.createVm();

  @override
  Widget build(BuildContext context) {
    return BindingScope<TVm>(
      vm: vm,
      adapter: const BindingProviderAdapter<TVm>(),
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Builder(
          builder: (innerContext) => widget.builder(innerContext, vm),
        ),
      ),
    );
  }
}
```

`BindingScope` stores the VM and adapter inside an `InheritedWidget` so helpers like `xamlBind`, `xamlCommand`, and visual-state triggers can reach them without threading parameters through every builder. It now also subscribes to per-binding `ValueListenables`, so bindings automatically rebuild when adapters expose fine-grained change notifications instead of relying on an entire `ChangeNotifier` tree to flip.

## Adapters: Generated vs. `BindingProvider`

Adapters translate string paths from `{bind}` / `{wire}` markup to strongly typed Dart:

- **`BindingProviderAdapter<TVm>`** is the simplest option—your VM implements `BindingProvider` and handles `switch/case` lookups itself. See `examples/7gui_app/lib/viewmodels/counter_vm.dart`.
- **Generated adapters** (Phase 2.5) remove the boilerplate by emitting strongly typed getter/setter methods per ViewModel.
- **Custom adapters** can derive from `BindingAdapter<TVm>` when you need to compose Riverpod, Signals, or other reactive models.

Whichever path you choose, return `ValueListenables` for properties that need rebuilds so generated widgets can subscribe efficiently.

## Binding APIs

Runtime helpers surface the core markup primitives:

- `xamlBind<T>(context, vm, 'path')` – resolves `{bind path=...}` expressions using the current `BindingScope`.
- `xamlUpdateBinding(context, vm, request, value)` – pushes values back into the VM via `BindingAdapter.setValue` for two-way/`oneWayToSource` scenarios.
- `xamlCommand(context, vm, 'name')` – retrieves a `Command` object (see below) for `{wire ...}` semantics.
- `xamlResource(context, 'Key', dynamic: true?)` – powers `{res key=...}` lookups inside the nearest `ResourceScope`.

Template-specific helpers such as `XamlTemplateBuilder` and `TemplateEmissionContext` ensure `item`/`index` aliases survive through generated closures.

## Commands & `CommandBuilder`

Declarative commands mirror WPF’s `ICommand` pattern:

```dart
final Command save = Command(
  () => repo.save(),
  canExecute: formIsValidListenable,
);

CommandBuilder(
  command: save,
  builder: (context, enabled, invoke) {
    return ElevatedButton(
      onPressed: invoke,
      child: const Text('Save'),
    );
  },
);
```

`xamlCommand` fetches the same object when `{wire}` markup references it, and `CommandBuilder` gives you an easy way to mirror enable/disable state inside custom widgets. Generated adapters now synthesize commands for `{wire method=...}` usage, so compile-time widgets and runtime-loaded trees resolve the same `Command` instances regardless of whether the ViewModel exposes dedicated command properties.

## Resources

Wrap any subtree needing `{StaticResource}` or `{DynamicResource}` support with `ResourceScope`:

```dart
ResourceScope(
  dictionary: myDictionary,
  child: UiCounterPage(vm: vm),
);
```

`ResourceDictionary` chains itself to ancestor scopes automatically, so lookups can flow through page/app-level dictionaries without extra plumbing. Use `xamlResource(context, 'Key')` for static lookups or pass `dynamic: true` when the widget should rebuild as values change. When a key is missing, the runtime falls back to `Theme.of(context)` and registered ThemeExtensions (types can implement `ResourceValueProvider` for nested keys), which unlocks references like `{res key=Theme.textTheme.titleLarge}`.

## Control Flow & Templates

| Markup | Runtime helper |
| --- | --- |
| `<x:If test="{bind ...}">` | `XamlIf(test: ..., child: ...)` |
| `<x:For items="{bind ...}">` | `XamlFor(items: ..., builder: (ctx, item, index) { ... })` |
| `<ItemsControl>` | `XamlItemsControl` (with `scrollable` + `axis`) |

`TemplatePropertyValue` handles builder closures so `item`/`index` locals are always strongly typed.

## Visual States & Triggers

`VisualStateBuilder` keeps trigger-driven styles self‑contained:

```xml
<Text data="{bind path=count}">
  <x:VisualStates initial="normal">
    <x:VisualState name="normal">
      <x:Setter property="style" value="{val TextStyle(color: Colors.black)}" />
    </x:VisualState>
    <x:VisualState name="positive">
      <x:Setter property="style" value="{val TextStyle(color: Colors.green)}" />
    </x:VisualState>
  </x:VisualStates>
  <x:Triggers>
    <x:Trigger condition="{Trigger state=positive binding={bind path=hasCountTrigger}}" />
  </x:Triggers>
</Text>
```

Generates:

```dart
VisualStateBuilder(
  states: [
    VisualState(
      name: 'normal',
      properties: [
        VisualStateProperty(name: 'style', value: TextStyle(color: Colors.black)),
      ],
    ),
    VisualState(
      name: 'positive',
      properties: [
        VisualStateProperty(name: 'style', value: TextStyle(color: Colors.green)),
      ],
    ),
  ],
  triggers: [
    VisualStateTrigger<bool>(
      stateName: 'positive',
      listenable: xamlBind<ValueListenable<bool>>(context, vm, 'hasCountTrigger'),
    ),
  ],
  builder: (context, states) {
    return FxText(
      data: xamlBind<String>(context, vm, 'count'),
      style: states.get<TextStyle>('style'),
    );
  },
);
```

Each `VisualStateProperty` animates via the built-in tween registry, and triggers can target either `ValueListenable<bool>`s or arbitrary typed values using `equals` predicates.

## Routed Events

The routed event helpers mimic Flutter’s `Notification` bubbling pattern:

```dart
ElevatedButton(
  onPressed: () => raiseRoutedEvent(context, 'Save', payload: docId),
);

RoutedEventListener(
  eventName: 'Save',
  onEvent: (evt) {
    vm.save(evt.payload as String);
    return true; // stop bubbling
  },
  child: child,
);
```

Generated code can attach `RoutedEventListener`s to emulate WPF-style event routing without requiring manual plumbing.

## Testing Tips

- Wrap generated widgets with `BindingScope` inside your widget tests, passing fake VMs/adapters, just like production.
- The runtime has dedicated tests (`packages/xaml_runtime/test`) for command and visual-state behavior; mimic those patterns when adding new features.
- Because `xaml_runtime` is Flutter-first, it supports `flutter test --platform=vm` with no plugin dependencies.
