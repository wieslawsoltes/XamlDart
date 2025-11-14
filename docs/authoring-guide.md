# XamlDart Authoring Guide

This guide shows how to author Flutter-first XAML files that align with the concept document. It covers file structure, binding idioms, event wiring, resources, and runtime hot reload expectations.

## File Layout & Conventions

* Place page/user-control `.xaml` files under `lib/ui` (or similar) so `build_runner` picks them up.
* Match file names to class names (e.g., `counter_page.xaml` + `x:Class="pages/CounterPage"`).
* Reference the Widget Registry namespaces needed by your layout: `xmlns="urn:flutter"` and `xmlns:x="urn:fx"` are standard; add `xmlns:pkg="package:foo"` for third-party widgets.
* Pair each `.xaml` with a ViewModel class in Dart. The VM exposes `ValueNotifier` properties, controllers, and `Command` objects referenced by `{bind}` / `{wire}`.

## Counter Sample (7GUIs)

```xaml
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="pages/CounterPage" x:DataType="CounterVM">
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
* Routed command patterns are supported through a planned `Command` type exported by `xaml_runtime`.

## Resources & Styles

* Declare resources at any element using `<resources>` child nodes:
  ```xaml
  <Page.resources>
    <Color x:Key="AccentColor">#FF0066</Color>
    <TextStyle x:Key="HeadingStyle" FontSize="24" FontWeight="Bold" />
  </Page.resources>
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
