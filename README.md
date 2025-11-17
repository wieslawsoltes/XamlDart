# XamlDart

Flutter-first XAML tooling for Dart and Flutter. XamlDart lets you describe UI declaratively in familiar XAML syntax, compile it into const-friendly Flutter widgets, and even load markup at runtime while keeping bindings, resources, and hot reload support in sync across pipelines.

## Highlights
- End-to-end toolchain covering authoring, parsing, binding analysis, Dart emission, and runtime execution layers described in `docs/*`.
- Batteries-included runtime (`packages/xaml_runtime`) with binding scopes, resource dictionaries, routed events, commands, and visual-state helpers that generated widgets consume automatically.
- Runtime loader (`packages/xaml_runtime_loader`) that parses `.xaml` assets/strings on the fly, validates ViewModel adapters via secure handshakes, and instantiates widgets using generated factory maps.
- Reference 7GUIs app (`examples/7gui_app`) proving build_runner integration, CLI watch mode, runtime loading, and hot reload workflows.

## Packages
| Package | Type | Description |
| --- | --- | --- |
| `packages/dart2xaml` | Dart CLI + build_runner builder | Parses `.xaml`, performs binding analysis, emits `.xaml.dart` widgets + ViewModel adapters, and ships a watch-enabled CLI (`dart run dart2xaml`). |
| `packages/xaml_runtime` | Flutter runtime utilities | Hosts `BindingScope`, resource scopes, command helpers, routed events, visual-state builders, and template glue that compiled widgets rely on. |
| `packages/xaml_runtime_loader` | Runtime loader | Parses markup at runtime, enforces adapter handshakes, caches documents, and builds widgets via generated factory maps. |
| `examples/7gui_app` | Flutter sample | Demonstrates compile-time generation, hot reload, runtime loader usage, and the shared widget registry. |

## Detailed Feature Matrix
| Area | Feature | Details | Key Assets |
| --- | --- | --- | --- |
| Parsing & Codegen | Flutter-first XAML dialect | Supports `xmlns="urn:flutter"` plus `xmlns:x="urn:fx"` directives (`x:Class`, `x:DataType`, `x:Name`, `x:If`, `x:For`) and markup extensions (`{bind}`, `{wire}`, `{res}`, `{val}`, `{anim}`). | `docs/dialect.md`, `docs/features.md` |
| Parsing & Codegen | AST + coercion pipeline | `dart2xaml` parses XAML into an AST, performs property coercion (literal values, enums, `EdgeInsets`, `Color`), and tracks directives for compile/runtime parity. | `packages/dart2xaml/lib/src` |
| Parsing & Codegen | Binding analyzer | Resolves `{bind}`, `{wire}`, `{res}` expressions, template locals, namespace directives, and generates strongly typed binding descriptors. | `packages/dart2xaml/lib/src/binding_analyzer.dart` |
| Parsing & Codegen | Dart emitter | Emits const-friendly widget trees, auto-injects `Key` for `x:Name`, hoists reusable closures, and wires template builders. | `packages/dart2xaml/lib/src/dart_emitter.dart` |
| Runtime (`xaml_runtime`) | Binding scopes & adapters | `BindingScope` pairs ViewModels with adapters (`BindingProviderAdapter`, custom adapters) so `xamlBind`/`xamlCommand` resolve without reflection. | `packages/xaml_runtime/lib/runtime.dart` |
| Runtime (`xaml_runtime`) | Resource dictionaries | `ResourceScope` provides cascading dictionaries, `{StaticResource}`/`{DynamicResource}` semantics, theme fallbacks, and `xamlResource` helpers. | `packages/xaml_runtime/lib/resource_scope.dart` |
| Runtime (`xaml_runtime`) | Control-flow helpers | `XamlIf`, `XamlFor`, `XamlItemsControl`, and `XamlDataTemplate` replicate `<x:If>`, `<x:For>`, template caching, and list rendering semantics. | `packages/xaml_runtime/lib/controls.dart` |
| Runtime (`xaml_runtime`) | Command helpers | `Command`/`CommandBuilder` compose execute callbacks with `ValueListenable<bool>` enablement and integrate with `{wire}` bindings. | `packages/xaml_runtime/lib/command.dart` |
| Runtime (`xaml_runtime`) | Routed events | Lightweight bubbling via `RoutedEvent`, `RoutedEventListener`, and `raiseRoutedEvent` built on Flutter `Notification`. | `packages/xaml_runtime/lib/runtime.dart` |
| Runtime (`xaml_runtime`) | Visual states & triggers | `VisualStateBuilder`, `VisualState`, `VisualStateTrigger`, and `{Trigger ...}` markup turn declarative state definitions into tweened style deltas backed by `AnimationController`. | `docs/features.md`, `packages/xaml_runtime/lib/visual_state.dart` |
| Runtime (`xaml_runtime`) | Directive-aware analysis | Analyzer/emitter understand `<x:VisualStates>` and `{Trigger}` markup so declarative triggers compile into runtime visual-state systems automatically. | `docs/features.md` |
| Runtime Loader | Runtime parser & loader | `RuntimeXamlParser` + `RuntimeXamlLoader` reuse registry metadata, perform value coercion, expose caching hooks, and support asset/string/network sources. | `docs/runtime-loader.md`, `packages/xaml_runtime_loader/lib/src` |
| Runtime Loader | Adapter handshake | `ViewModelAdapterRegistry` enforces `BindingAdapterHandshake` (data type + signature) validation before runtime markup can bind to a ViewModel. | `packages/xaml_runtime_loader/lib/view_model_adapter_registry.dart` |
| Runtime Loader | Generated factories | Builder-generation script creates `RuntimeWidgetFactory` maps so runtime markup and compile-time code share widget metadata coverage. | `examples/7gui_app/tool/generate_runtime_widget_builders.dart` |
| Runtime Loader | Runtime helpers | Binding helpers (`xamlBind`, `xamlResource`), template locals (`item`, `index`), and directive wrappers ensure runtime-generated trees behave like compile-time output. | `packages/xaml_runtime_loader/lib/runtime_widget_factory.dart` |
| Binding System | VM resolution | Bindings resolve against the current ViewModel context captured by `BindingScope`, leveraging adapters for strongly typed getter/setter access. | `docs/features.md`, `docs/runtime.md` |
| Binding System | Template locals | Analyzer detects template locals (`item`, `index`, aliasing) and `RuntimeWidgetFactory`/generated code feed them into builders automatically. | `docs/features.md` |
| Binding System | Event wiring | `{wire method=Foo}` maps directly to ViewModel members (or closures) and emits command wrappers when needed, matching compile/runtime behavior. | `docs/features.md`, `docs/runtime.md` |
| Binding System | Resource resolution | `{res key=Name}` walks the cascading `ResourceScope` chain with Theme fallbacks and supports dynamic mode for runtime updates. | `docs/features.md`, `docs/runtime.md` |
| Tooling | build_runner builder | `dart2xaml|xaml_builder` watches `.xaml` files, emits `.xaml.dart` (and `.xaml.adapter.dart`) artifacts, and plays nicely with Flutter hot reload. | `docs/source-gen.md`, `packages/dart2xaml/build.yaml` |
| Tooling | CLI | `dart run dart2xaml --input page.xaml [--registry ...] [--watch]` offers single-shot builds, AST dumps, registry overrides, adapter signature embedding, a debounced watch loop, and emits `.xaml.dart.map` files linking generated Dart lines back to the source XAML. | `packages/dart2xaml/bin/dart2xaml.dart` |
| Tooling | VS Code extension | Registry-driven completions, hovers, diagnostics, and go-to definition for `.xaml` files plus a reloadable registry cache. | `tooling/vscode-xamldart` |
| Tooling | IntelliJ plugin (WIP) | Gradle-based project with a shared registry loader service to power completion/inspection contributors. | `tooling/intellij-xamldart` |
| Sample (`examples/7gui_app`) | Generated Flutter app | Demonstrates compile-time widgets, runtime wrappers, and shared ViewModel adapters inside a Material shell. | `examples/7gui_app/lib` |
| Sample (`examples/7gui_app`) | 7GUIs tasks | Includes Counter, Temperature Converter, Timer, and other demos selectable from the app to showcase bindings and directives. | `examples/7gui_app/lib/ui` |
| Sample (`examples/7gui_app`) | Feature showcase | Exercises bindings, commands, `x:If`, `x:For`, resource scopes, and build_runner integration plus runtime loader demos. | `docs/features.md`, `examples/7gui_app/README.md` |
| Usage Examples | Widget layout | `<Page>` + `<Column>` markup compiles into const-friendly Flutter widgets with strongly typed bindings. | `docs/features.md` |
| Usage Examples | `x:If` | Declarative conditionals compile into `XamlIf` widgets. | `docs/features.md` |
| Usage Examples | `x:For` & lists | Repeaters compile into `XamlFor` loops with typed builder closures. | `docs/features.md` |
| Usage Examples | Binding scope in Flutter | `BindingScope` + `ResourceScope` host generated pages while injecting adapters and resource dictionaries. | `docs/features.md`, `docs/runtime.md` |

## Architecture

### Compile-Time Pipeline
```
.xaml file
   ↓ (package:xml parser)
XamlDocument / AST
   ↓
Binding Analyzer (resolves {bind}/{wire}/{res}, template locals, resources)
   ↓
Dart Emitter (const-friendly widgets + ViewModel adapters)
   ↓
Generated *.xaml.dart + *.xaml.adapter.dart using xaml_runtime helpers
```
Key behaviors:
- Widget registry (`concepts/registry/flutter_core.json`) maps tags/attributes to Dart constructors, attached-property wrappers, and import metadata.
- Property coercion and binding validation raise diagnostics with `XamlLocation` context, ensuring invalid markup fails fast.
- Emitted widgets import `package:xaml_runtime/runtime.dart`, wrap directive nodes with helper widgets, register `x:Name` keys, and expose typed `vm` parameters derived from `x:DataType`.

### Runtime Loader Pipeline
```
Asset / network / string
   ↓ RuntimeXamlParser (shared registry + converters)
RuntimeXamlDocument
   ↓ RuntimeXamlLoader (caching, diagnostics)
   ↓ ViewModelAdapterRegistry (handshake validation)
RuntimeWidgetFactory + generated builders
   ↓ Flutter tree (BindingScope + ResourceScope)
```
Highlights:
- Loader shares coercion/binding logic with compile-time pipeline to preserve parity.
- `x:AdapterSignature` metadata stored in `.xaml` ensures adapters are selected automatically and mismatches fail fast.
- Runtime templates resolve to closures compatible with `XamlDataTemplate` and `XamlItemsControl`, so runtime trees honor the same templating surface as generated code.

### Core Runtime Primitives
- **BindingScope** – Stores the active ViewModel/adapter and exposes `xamlBind`, `xamlCommand`, `xamlResource`, and template locals to generated widgets and runtime factories.
- **ResourceScope & ResourceDictionary** – Provide cascading resource lookups with Theme extension fallbacks and `InheritedWidget` invalidation for `{DynamicResource}`.
- **Command & CommandBuilder** – Wrap actions with enablement listenables and supply `VoidCallback`s (or awaited async callbacks) to widgets.
- **VisualStateBuilder** – Describes property sets + tweens, orchestrates `AnimationController`s, and wires triggers to `ValueListenables`.
- **Routed events** – Implement WPF-style bubbling on top of Flutter `Notification` to keep event wiring declarative.

## Usage

### Prerequisites
- Flutter 3.16+ and Dart SDK 3.2+.
- `build_runner` if you want automatic code generation; otherwise run the CLI manually.
- Widget registry JSON (ship your own or reuse `packages/dart2xaml/assets/registry/flutter_core.json`).

### Compile a Single File via CLI
```bash
dart run dart2xaml \
  --input lib/ui/counter.xaml \
  --registry package:dart2xaml/assets/registry/flutter_core.json \
  --watch
```
Flags:
- `--output` overrides the generated widget path (defaults to `<input>.xaml.dart`).
- `--adapter-output` moves the generated ViewModel adapter.
- `--dump-ast` prints the parsed tree for diagnostics.
- `--watch` turns on a debounced watcher for the source and registry files; pair with `flutter run` hot reload.

Every run also emits `<input>.xaml.dart.map`, a JSON source map that records the generated Dart line/column for each XAML element. DevTools or custom tooling can use it to translate stack traces back to the original `.xaml`.

### Build Runner Integration
Add `dart2xaml` to `dev_dependencies`, include the registry asset, and run:
```bash
flutter pub run build_runner watch --delete-conflicting-outputs
```
Every `lib/**/*.xaml` file produces a sibling `.xaml.dart` plus a `.xaml.dart.map` (and `.xaml.adapter.dart` when bindings require it), and Flutter hot reload picks up the regenerated files automatically. See `docs/source-gen.md` for configuration details.

### Flutter Hot Reload Workflow
1. Run `flutter pub run build_runner watch --delete-conflicting-outputs`.
2. In another terminal start `flutter run -d macos lib/main.dart` (or your target).
3. Edit `.xaml` files; the generator rewrites the Dart output and `flutter run` hot reloads (`r` if needed). Documented in `docs/hot-reload.md`.

### Runtime Loader Quick Start
```dart
final registryJson = await rootBundle.loadString('assets/registry/flutter_core.json');
final registry = WidgetRegistry.fromJson(registryJson);
final parser = RuntimeXamlParser(registry: registry);
final adapterRegistry = ViewModelAdapterRegistry()
  ..register(CounterVMAdapter.bindingHandshake, CounterVMAdapter.new);

final loader = RuntimeXamlLoader(
  parser: parser,
  adapterRegistry: adapterRegistry,
  cacheStore: MemoryCacheStore(),
);
final document = await loader.loadFromAsset('assets/xaml/runtime_counter.xaml');
final adapter = adapterRegistry.resolve<CounterVM>(
  dataType: CounterVMAdapter.bindingHandshake.dataType,
  signature: CounterVMAdapter.bindingHandshake.signature,
  viewModel: vm,
);
final factory = RuntimeWidgetFactory(generatedRuntimeWidgetBuilders);
final widget = factory.build(document.root, vm, adapter);
```
Wrap the resulting widget with `BindingScope` and `ResourceScope` just like compile-time output. Full walkthrough lives in `docs/runtime-loader.md`.

### Authoring Patterns
- Declare `x:Class` and `x:DataType` to emit typed `StatelessWidget`s with strongly typed `vm` fields (see `docs/authoring-guide.md`).
- Bind listenables with `{bind path=foo}`; use `mode=TwoWay` for controllers.
- Use `{wire method=increment}` for button handlers, optionally exposing `Command` objects when you need enablement.
- Encapsulate theme resources in `<x:Resources>` and access them via `{res key=HeadingStyle}`.

## Example App
- `examples/7gui_app` showcases the generator, runtime helpers, runtime loader demo, and shared registry assets.
- Run `flutter pub get` within the example, start the generator (`flutter pub run build_runner watch`), then launch `flutter run lib/main.dart`.
- The Runtime Counter screen demonstrates runtime loading via `RuntimeXamlLoader` + `RuntimeXamlWidget`.

## Repository Layout
| Path | Description |
| --- | --- |
| `packages/dart2xaml/` | Compiler, CLI, build_runner builder, widget registry assets. |
| `packages/xaml_runtime/` | Runtime bindings/resources/commands/visual-state helpers. |
| `packages/xaml_runtime_loader/` | Runtime parser, loader, adapter registry, widget factory. |
| `examples/7gui_app/` | 7GUIs showcase with compile-time and runtime demos. |
| `docs/` | Specifications for the dialect, registry, runtime, runtime loader, authoring guide, implementation plan, and hot reload workflows. |
| `concepts/` | Canonical registry JSON, runtime concepts, and samples referenced by docs. |

## Implementation Status & Roadmap
- Phases 1–4 from `docs/implementation-plan.md` are largely implemented (dialect, registry, compiler/codegen, runtime library, runtime loader). Remaining tasks include enhanced attached-property support, directive parity fixes, runtime element registration, and upcoming tooling (Phase 5+).
- `docs/phase-1-4-review.md` tracks observed gaps (element bindings, attached properties, runtime directive handling) plus remediation steps.
- Future milestones cover IDE tooling, analyzer commands, automated docs, expanded tests, and full 7GUIs coverage.

## Development & Testing
- Format/analyze via `dart analyze` inside each package (follow individual `analysis_options.yaml`).
- Run unit tests:
  ```bash
  dart test packages/dart2xaml
  dart test packages/xaml_runtime
  dart test packages/xaml_runtime_loader
  flutter test examples/7gui_app
  ```
- Regenerate runtime-builder maps for the sample:
  ```bash
  cd examples/7gui_app
  dart run tool/generate_runtime_widget_builders.dart \
    --registry assets/registry/flutter_core.json \
    --output lib/runtime/generated_runtime_widget_builders.dart
  ```
- Keep the widget registry JSONs versioned alongside code changes to maintain compile/runtime parity.

## Documentation
Key guides live under `docs/`:
- `features.md` – end-to-end feature descriptions and code snippets.
- `dialect.md` – grammar, namespaces, directives, markup extensions.
- `authoring-guide.md` – day-to-day authoring patterns.
- `runtime.md` – binding scopes, commands, routed events, visual states.
- `runtime-loader.md` – architecture and usage of the runtime loader.
- `source-gen.md` – build_runner integration.
- `hot-reload.md` – Flutter hot reload workflow.
- `implementation-plan.md` & `phase-1-4-review.md` – roadmap and current status.

## License
Distributed under the MIT License. See `LICENSE.TXT`.
