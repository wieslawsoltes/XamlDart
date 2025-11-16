# Runtime Loader Guide

Phase 4 adds a runtime pathway that mirrors the compile-time `dart2xaml` flow: the system parses `.xaml` strings/assets, validates them against the same widget registry, locks adapters via the generated handshake, instantiates widgets at runtime, and exposes a demo in `examples/7gui_app`. This document captures the design decisions, components, and usage patterns for the runtime loader so future phases can extend it confidently.

## Architecture Overview

```
Asset/String (XAML)
       ↓
RuntimeXamlParser (package:xaml_runtime_loader)
       ↓ (RuntimeXamlDocument)
RuntimeXamlLoader (caching, asset/network resolvers)
       ↓
ViewModelAdapterRegistry (handshake validation)
       ↓
RuntimeWidgetFactory + generated builders
       ↓
Flutter Widgets (XamlIf, XamlFor, FxPage, etc.)
```

Key goals:
- **Parity with compile-time generation**: reuse the same widget registry metadata and binding models so the runtime path understands bindings, directives, and templating just like the code generator does.
- **Secure adapter handshake**: every dynamically loaded tree must pair with a generated ViewModel adapter that matches the signature emitted at compile time. This prevents untrusted markup from calling arbitrary VM methods.
- **Flexible sources**: loaders can pull XAML from assets, memory, network, etc., with caching hooks to amortize parsing.

## Components

### Widget Registry
The loader consumes the same JSON registry used by `dart2xaml`. The canonical `flutter_core.json` lives at `concepts/registry/flutter_core.json` and is copied into:
- `packages/dart2xaml/assets/registry/flutter_core.json` (tooling)
- `examples/7gui_app/assets/registry/flutter_core.json` (demo)

Every widget entry includes the tag name, Dart class, import, and property metadata. The file now covers the full Flutter widget catalog (Material + core widgets) plus shared shims such as `FxPage` (defined in `package:xaml_runtime/runtime.dart`). That keeps both the compile-time and runtime pipelines in sync for Page roots, meaning resource scopes and scaffolds behave identically whether markup is compiled or loaded at runtime. The runtime generator uses this metadata to emit builder stubs, ensuring additions automatically flow through both pipelines. Projects can still extend the registry with additional JSON files for custom widgets or aliases.

### RuntimeXamlParser
`RuntimeXamlParser` (packages/xaml_runtime_loader/lib/src/runtime_parser.dart):
- Uses `package:xml` to parse text into `RuntimeXamlDocument` / `RuntimeXamlElement` trees.
- Reuses `WidgetRegistry`, `PropertyValueCoercer`, and `BindingExpression` from `dart2xaml` so literal coercion and binding syntax behave identically to compile-time.
- Supports directive nodes (`<x:If>`, `<x:For>`, `<x:VisualState>`, `<x:Trigger>`, etc.) via `RuntimeDirectiveElement`, preserving nested directive properties and child elements for the builder phase.

### Adapter Handshake & Registry
`ViewModelAdapterRegistry` stores factories keyed by the `BindingAdapterHandshake` (dataType + signature). Generated adapters from `dart2xaml` now emit:
- `bindingHandshake` constant (`BindingAdapterHandshake<TVm>`)
- `runtimeHandshake` override returning the constant
- Signature derived from class name + metadata hashed via SHA-1

Runtime adapters register via:
```dart
registry.register(CounterVMAdapter.bindingHandshake, CounterVMAdapter.new);
```
Resolving requires both the data type and signature. If anything mismatches, the registry throws, preventing unverified adapters from binding markup.

### RuntimeXamlLoader
Located at `packages/xaml_runtime_loader/lib/src/runtime_loader.dart`. Responsibilities:
- Parse XAML from strings/assets via `RuntimeXamlParser`.
- Cache parsed documents using pluggable `CacheStore` implementations (default `MemoryCacheStore`).
- Resolve assets via `rootBundle` (with customizable resolver for network/local files).
- Provide diagnostics/controls for caching (e.g., `useCache: false`).

### RuntimeWidgetFactory + Generated Builders
Runtime widget instantiation is split between:
1. `tool/generate_runtime_widget_builders.dart` (examples/7gui_app): reads one or more registry JSON files and writes `lib/runtime/generated_runtime_widget_builders.dart`, mapping tag names to builder functions. The script now accepts `--registry`, `--output`, and `--factory-import` switches so app projects can merge `flutter_core.json` with their own registries and emit builders into any package. Example:
   ```bash
   dart run tool/generate_runtime_widget_builders.dart \
     --registry assets/registry/flutter_core.json \
     --registry assets/registry/app_widgets.json \
     --output lib/runtime/generated_runtime_widget_builders.dart \
     --factory-import package:my_app/runtime/runtime_widget_factory.dart
   ```
2. `RuntimeWidgetFactory<TVm>` (`package:xaml_runtime_loader/runtime_widget_factory.dart`):
   - Receives the builder map and constructs widgets using the correct builder for each `RuntimeXamlElement`.
   - Requires a Flutter `BuildContext` so `{res}` lookups flow through `ResourceScope` just like compile-time widgets.
   - Resolves `{bind}` expressions (including template locals from `<x:For>`), `{wire}` callbacks (via adapter commands), and literal values using the runtime adapter.
   - Wraps directive nodes by generating `XamlIf`, `XamlFor`, etc., so conditional flow and templated children behave like their compile-time counterparts.

`RuntimeWidgetFactory` is generic over the ViewModel type, so each runtime screen can keep strong typing for its adapters without duplicating builder maps. This approach ensures runtime instantiation stays in sync with compile-time metadata: when the registry grows, rerunning the generator extends the runtime coverage automatically.

### RuntimeXamlWidget
`RuntimeXamlWidget<TVm>` (shipped from `package:xaml_runtime_loader/runtime_xaml_widget.dart`) sits on top of the loader/factory stack and owns the async glue:
```dart
RuntimeXamlWidget<CounterVM>(
  loader: loader,
  factory: factory,
  adapterRegistry: adapterRegistry,
  assetPath: 'assets/xaml/runtime_counter.xaml',
  vm: vm,
  placeholder: const CircularProgressIndicator(),
);
```
It loads the requested asset, validates the adapter handshake declared via `x:DataType`/`x:AdapterSignature`, and hands the parsed `RuntimeXamlDocument` to `RuntimeWidgetFactory`. When your markup relies on `{res}` bindings, wrap the widget in a `ResourceScope` that seeds the required keys so runtime-loaded trees see the same dictionary entries as their compile-time siblings. The CLI now backfills `x:AdapterSignature` whenever it emits a ViewModel adapter so runtime assets stay in sync automatically.

### Sample Demo
`examples/7gui_app` includes the "Runtime Counter (Loader)" entry:
- Loads the shared registry JSON and registers `CounterVmAdapter` via handshake.
- Uses `RuntimeXamlLoader` to parse `assets/xaml/runtime_counter.xaml`.
- Passes the document + adapter to `RuntimeWidgetFactory` to render the tree.
- Shows metadata (root tag, child count, adapter signature) and a live widget preview to verify bindings/hot reload.

## Usage Recipe
1. **Load registry & adapters**:
   ```dart
   final registryJson = await rootBundle.loadString('assets/registry/flutter_core.json');
   final widgetRegistry = WidgetRegistry.fromJson(registryJson);
   final parser = RuntimeXamlParser(registry: widgetRegistry);

   final adapterRegistry = ViewModelAdapterRegistry()
     ..register(CounterVMAdapter.bindingHandshake, CounterVMAdapter.new);
   ```
2. **Create loader**:
   ```dart
   final loader = RuntimeXamlLoader(
     parser: parser,
     adapterRegistry: adapterRegistry,
     cacheStore: MemoryCacheStore(),
   );
   ```
3. **Parse asset/network/string**:
   ```dart
   final document = await loader.loadFromAsset('assets/xaml/runtime_counter.xaml');
   ```
4. **Resolve adapter**:
   ```dart
   final adapter = adapterRegistry.resolve<CounterVM>(
     dataType: CounterVMAdapter.bindingHandshake.dataType,
     signature: CounterVMAdapter.bindingHandshake.signature,
     viewModel: vm,
   );
   ```
5. **Instantiate widgets**:
   ```dart
   final factory = RuntimeWidgetFactory(generatedRuntimeWidgetBuilders);
   final widget = factory.build(document.root, vm, adapter);
   ```
6. **Host inside your app** (planned `RuntimeXamlWidget` can wrap these steps for you).

## Parity Surface Tests
To prevent the runtime loader and compile-time generator from drifting apart, the repository now contains a shared fixture (`packages/xaml_runtime_loader/test/fixtures/parity_surface.xaml`) and an accompanying test suite (`packages/xaml_runtime_loader/test/compiled_runtime_parity_test.dart`). Each test parses the same XAML through `dart2xaml`’s `BindingAnalyzer` and the runtime `RuntimeXamlParser`, then asserts that:
- Resource dictionaries carry identical keys/values across both pipelines.
- Bindings (including directive bindings like `x:If`/`x:Else`) resolve to the same `BindingExpression` metadata and counts.
- Literal coercion (e.g., `EdgeInsets`, `Color`) materializes equivalent Dart expressions and runtime objects.

Treat this fixture as the canonical parity contract: add new scenarios there (visual states, commands, additional directives) whenever the dialect grows so regressions are caught in both compile-time and runtime loaders simultaneously.

## Guardrails & Diagnostics
- Register adapters explicitly; never bypass the handshake.
- Validate remote sources and consider hashing/signatures for hot-updated bundles.
- Expose loader errors to the user (widgets/logs) so mis-typed bindings or schema mismatches are easy to diagnose.
- Fallback to compiled widgets when runtime parsing fails to avoid blank screens.
- Clear or disable caches when iterating quickly to ensure you’re viewing fresh markup.

## Roadmap
- **Directive parity**: Parser/factory already supports `<x:If>` and `<x:For>`; visual states and resource dictionaries are queued for implementation as the registry grows.
- **Widget host**: `RuntimeXamlWidget` will wrap the loader + factory and trigger rebuilds on asset changes (Phase 4.4 follow-up).
- **Schema generation**: future tooling may allow generating runtime builders as part of `dart2xaml` so third-party packages can plug in automatically.

## References
- `packages/xaml_runtime_loader/lib/src/runtime_parser.dart`
- `packages/xaml_runtime_loader/lib/src/runtime_loader.dart`
- `examples/7gui_app/tool/generate_runtime_widget_builders.dart`
- `examples/7gui_app/lib/runtime/runtime_widget_factory.dart`
- `docs/runtime.md` (BindingScope/Command/Routed events)
