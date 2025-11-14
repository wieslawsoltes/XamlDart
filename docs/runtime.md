# XamlRuntime Overview

This module powers directive helpers like `XamlIf`, `XamlFor`, and templated ItemsControls that underpin the XAML directives.

## `BindingScope` and Adapters

Wrap your VM with `BindingScope` so `xamlBind()` has context:
```dart
BindingScope(
  vm: vm,
  adapter: const BindingProviderAdapter<CounterVM>(),
  child: buildCounter(context, vm),
);
```

## Resource scopes

Use `ResourceScope` + `ResourceDictionary` to back `{StaticResource}`:
```dart
ResourceScope(
  dictionary: ResourceDictionary(),
  child: child,
);
```

## `XamlIf`

Generated from `<x:If test="{bind ...}">...</x:If>`:
```dart
XamlIf(
  test: xamlBind<bool>(context, vm, 'hasCount'),
  child: FxText(data: 'Count is positive'),
)
```

## `x:For`, `XamlFor`, and `XamlItemsControl`

Writing `<x:For items="{bind path=history}">` compiles to `XamlFor` with an inline builder closure. Use `{val ...}` to refer to the `item` or `index` locals:

```xml
<x:For items="{bind path=history}">
  <Text data="{val 'Item #' + index.toString() + ': ' + item}" />
</x:For>
```

Generated Dart:

```dart
XamlFor(
  items: xamlBind<Iterable<dynamic>>(context, vm, 'history'),
  builder: (context, item, index) {
    return Text('Item #$index: $item');
  },
)
```

`XamlItemsControl` offers a scrollable alternative with `axis` and `scrollable` options to emulate ListView/Row/Column patterns.
