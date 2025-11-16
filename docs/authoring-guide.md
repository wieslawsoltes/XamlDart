# XamlDart Authoring Guide

This guide shows how to author Flutter-first XAML files that align with the concept document. It covers file structure, binding idioms, event wiring, resources, and runtime hot reload expectations.

## File Layout & Conventions

* Place page/user-control `.xaml` files under `lib/ui` (or similar) so `build_runner` picks them up.
* Match file names to class names (e.g., `counter_page.xaml` + `x:Class="pages/CounterPage"`).
* Reference the Widget Registry namespaces needed by your layout: `xmlns="urn:flutter"` and `xmlns:x="urn:fx"` are standard; add `xmlns:pkg="package:foo"` for third-party widgets.
* Pair each `.xaml` with a ViewModel class in Dart. The VM exposes `ValueNotifier` properties, controllers, and `Command` objects referenced by `{bind}` / `{wire}`.

## Counter Sample (7GUIs)

```xaml
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="pages/CounterPage" x:DataType="package:example/viewmodels/counter_vm.dart#CounterVM">
  <Scaffold>
    <appBar>
      <AppBar title="{bind path=title}" />
    </appBar>
    <body>
      <Padding padding="{val EdgeInsets.all(16)}">
        <Column mainAxisSize="min" childrenSpacing="{val 12}">
          <Text data="{bind path=count}" style="{val TextStyle(fontSize: 32)}" />
          <Row childrenSpacing="{val 8}">
            <ElevatedButton onPressed="{wire method=increment}" child="{val Text('+')}" />
            <ElevatedButton onPressed="{wire method=decrement}" enabled="{bind path=canDecrement}" child="{val Text('-')}" />
          </Row>
        </Column>
      </Padding>
    </body>
  </Scaffold>
</Page>
```

`x:Class` identifies the public widget name emitted into the generated `.xaml.dart` file, while `x:DataType` uses the `package:some_package/path/to_vm.dart#TypeName` form so the emitter can import and strongly type the `vm` field for bindings.

### Matching ViewModel Snippet

```dart
class CounterVM with ChangeNotifier {
  final count = ValueNotifier<int>(0);
  ValueListenable<bool> get canDecrement => count.map((v) => v > 0);

  String get title => 'Count \\${count.value}';

  void increment() => count.value++;
  void decrement() {
    if (count.value == 0) return;
    count.value--;
  }
}
```

`dart2xaml` generates a widget that listens to `count` via `ValueListenableBuilder`, wires `onPressed` handlers to the VM methods, and rebuilds the AppBar title through `AnimatedBuilder` on `ChangeNotifier`.

## Bindings & Two-Way Updates

* `{bind}` defaults to `OneWay`. Use `mode=TwoWay` when binding to text fields or slider values:
  ```xaml
  <TextField controller="{bind path=nameController mode=TwoWay}" />
  ```
  Ensure the VM owns the controller to preserve state across hot reloads.
* To bind to a nested listenable (e.g., `person.name`), expose a read-only ValueListenable or create a computed getter so the generator can subscribe without reflection.
* Use `target` for specialized bindings: `<Slider value="{bind path=progress target=value}" />`.

## Event Wiring & Commands

* `{wire}` connects UI events to VM methods. The signature can be void or return a Future; async methods are awaited by generated code when necessary.
* For enable/disable semantics, expose a `ValueListenable<bool>` (e.g., `canSave`) and bind to widget `enabled`/`onPressed` combos.
* Routed command patterns are implemented through the `Command` helpers in `xaml_runtime`. Wrap imperative actions in a `Command` so you can listen to its `canExecute` listable and request a `VoidCallback` when it is valid.
  ```dart
  final save = Command(
    () => repo.save(form.value),
    canExecute: form.isValidListenable,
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
  Commands can also be resolved through the binding helpers (`xamlCommand(context, vm, 'save')`) when generated code needs to look them up.

## Routed Events

* Use the `RoutedEvent` wrappers when child widgets need to bubble notifications up the tree without threading callbacks through every level.
* Raise an event from anywhere in the subtree via `raiseRoutedEvent(context, 'ItemTapped', payload: itemId);`.
* Listen for routed events higher in the tree with `RoutedEventListener`, optionally filtering by name:
  ```dart
  RoutedEventListener(
    eventName: 'ItemTapped',
    onEvent: (evt) {
      final id = evt.payload as int;
      vm.onItemTapped(id);
      return true; // mark handled to stop bubbling
    },
    child: child,
  );
  ```

## Triggers & Visual States

* Wrap widgets that need style/state transitions in `VisualStateBuilder`. Provide a list of `VisualState`s composed of `VisualStateProperty` entries that describe the property name, target value, and (optionally) a tween factory for custom easing.
* Feed a `ValueListenable<String?>` via `stateListenable` when you already track explicit state names (e.g., `vm.visualState`). Otherwise, supply one or more `VisualStateTrigger`s that flip states based on boolean/data listenables.
* Example hover highlight that animates both background color and scale:
  ```dart
  final isHovered = ValueNotifier<bool>(false);

  VisualStateBuilder(
    states: const [
      VisualState(
        name: 'normal',
        properties: [
          VisualStateProperty(name: 'background', value: Color(0xFF1976D2)),
          VisualStateProperty(name: 'scale', value: 1.0),
        ],
      ),
      VisualState(
        name: 'hovered',
        properties: [
          VisualStateProperty(name: 'background', value: Color(0xFF0D47A1)),
          VisualStateProperty(
            name: 'scale',
            value: 1.05,
            tweenFactory: (begin, end) => Tween<double>(begin: begin as double, end: end as double)
                .chain(CurveTween(curve: Curves.easeOut)),
          ),
        ],
        duration: Duration(milliseconds: 150),
        curve: Curves.easeOut,
      ),
    ],
    triggers: [
      VisualStateTrigger<bool>(
        stateName: 'hovered',
        listenable: isHovered,
      ),
    ],
    builder: (context, values) {
      final color = values.get<Color>('background') ?? Colors.transparent;
      final scale = values.get<double>('scale') ?? 1.0;
      return MouseRegion(
        onEnter: (_) => isHovered.value = true,
        onExit: (_) => isHovered.value = false,
        child: Transform.scale(
          scale: scale,
          child: Container(
            color: color,
            child: const Text('Hover me'),
          ),
        ),
      );
    },
  );
  ```
* `VisualStateBuilder` animates between property sets with a shared `AnimationController`, so binding analysis can translate XAML property/data triggers into these runtime structures without bespoke widget code.
* When authoring XAML, declare visual states inline with `<x:VisualStates>` / `<x:VisualState>` blocks and connect them to `{Trigger ...}` descriptors:
  ```xaml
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
  The analyzer wraps the widget in a `VisualStateBuilder` and generates `VisualStateTrigger<bool>` wiring that listens to the supplied ValueListenable.

## Resources & Styles

* Declare resources at any element using the `<x:Resources>` directive (each `<x:Resource>` provides a `key` and either a `value` attribute or an inline element):
```xaml
<x:Resources>
  <x:Resource key="AccentColor" value="{val Color(0xFFFF0066)}" />
  <x:Resource key="HeadingStyle" value="{val TextStyle(fontSize: 24, fontWeight: FontWeight.bold)}" />
</x:Resources>
```
* Reference resources via `{res key=HeadingStyle}`. Use `mode=dynamic` when the resource may change at runtime (e.g., theme switching).

## Control Flow & Templates

* Conditional elements leverage `x:If` / `x:Else`:
  ```xaml
  <x:If test="{bind path=showDetails}">
    <DetailsPanel />
  </x:If>
  <x:Else>
    <Text data="Details hidden" />
  </x:Else>
  ```
* Repeaters use `x:For` and bind to iterable sources:
  ```xaml
  <x:For items="{bind path=items}" as="item" index="i">
    <ListTile title="{bind path=item.name}" subtitle="{bind path=i}" />
  </x:For>
  ```
* Data templates compile to builder closures; upcoming `ItemsControl`/`ListView` tags will use `<x:ItemTemplate>` sections.

## Hot Reload Expectations

* When `build_runner` regenerates Dart from XAML, Flutter hot reload picks up the changes without a restart as long as the `x:Class` widget is in the widget tree.
* Bindings remain stable across reloads because controllers/listenables live in the VM, not the generated widget.

---

These authoring guidelines complete Phase 1.5 by documenting concrete patterns for bindings, events, resources, and samples aligned with the concept document.
