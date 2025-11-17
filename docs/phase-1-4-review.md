# Phase 1–4 Review

## Overview
- Parsed the current plan in `docs/implementation-plan.md` and cross‑checked the shipped code in `packages/dart2xaml`, `packages/xaml_runtime`, and `packages/xaml_runtime_loader`.
- Focused on “working solution” criteria for grammar/AST/registry (Phase 1), compile-time compiler/codegen (Phase 2), runtime helpers (Phase 3) and runtime loader (Phase 4).
- Looked for shortcuts where the implementation deviates from the promised surface area (bindings, directives, attached properties, runtime parity) and recorded concrete file references.

## Phase Findings

### Phase 1 – Dialect, Registry & AST
- **`x:Name` semantics stop at keys.** `element.name` is parsed (`packages/dart2xaml/lib/src/ast.dart`) yet the emitter only uses it to emit `ValueKey`s (`packages/dart2xaml/lib/src/dart_emitter.dart:150–154`). No code participates in the `xamlRegisterElement` flow (`packages/xaml_runtime/lib/runtime.dart:790–828`), so `{bind source=element ...}` can never resolve.
- **Attached-property metadata is stranded.** The parser and analyzer happily capture attached attributes/elements (`packages/dart2xaml/lib/src/binding_analyzer.dart:455–824`), but nothing ever consumes `AnalyzedElement.attachedProperties`. This makes the registry entries for grids/rows meaningless today.
- **Runtime-side directives lose their host context.** The runtime parser stores directive nodes (e.g., `<x:If>`) separately from the normal child list (`packages/xaml_runtime_loader/lib/src/runtime_parser.dart:105–170`), so later phases must explicitly stitch them back or the tree loses siblings.

### Phase 2 – `dart2xaml` Compiler & Codegen
- **Attached properties never reach generated widgets.** `AnalyzedElement.attachedProperties` is ignored by the emitter (`packages/dart2xaml/lib/src/dart_emitter.dart` has no references), so compile-time output cannot set `Grid.row`, `Flex.order`, etc. This is a core parity gap with WPF/XAML expectations.
- **Element bindings never work.** Because no generated widget registers/unregisters `x:Name` with `BindingScope`, `BindingSourceType.element` in bindings always fails at runtime even though the DSL advertises `{bind source=element Foo ...}`.
- **CLI lacked watch/hot-reload support.** `packages/dart2xaml/bin/dart2xaml.dart` used to only expose single-shot `--input/--output` options, so there was no `--watch`, filesystem observer, or hot-reload integration even though Phase 2.7/2.8 were marked complete. The CLI now accepts `--watch`, keeps a rolling build loop, and teaches authors (via the new console banner) how to pair it with `flutter run --hot` for incremental feedback.

### Phase 3 – Runtime Library (`packages/xaml_runtime`)
- **Element-registration APIs exist but are unused.** `BindingScope` exposes `_registerElementBinding` plus the public `xamlRegisterElement`/`xamlUnregisterElement` helpers (`packages/xaml_runtime/lib/runtime.dart:617–828`), yet no generated or runtime-loaded widget invokes them. As a result, the routing path for `BindingSourceType.element` (lines 1494–1674) is dead code.
- **Template locals only work in generated code.** Compile-time templates become closures via `TemplatePropertyValue`, but the runtime half offers no hook for declarative templates. This prevents future adapters (e.g., runtime `ItemsControl`) from reusing the same binding APIs.

### Phase 4 – Runtime Loader (`packages/xaml_runtime_loader`)
- **Directive wrapping replaces, rather than augments, widgets.** `_wrapDirectives` (`packages/xaml_runtime_loader/lib/runtime_widget_factory.dart:243–319`) overwrites the built widget with the directive result (`result = XamlIf(...)` / `XamlFor(...)`) and never reinserts the original `child`. Any element containing both `<x:If>` and normal children therefore loses its base widget/subtree.
- **Attached properties are parsed but never applied.** `RuntimeXamlElement.attachedProperties` is populated (`packages/xaml_runtime_loader/lib/src/runtime_parser.dart:37–503, 1253–1266`), yet the factory never reads or forwards them. Layout shims and attached behaviors cannot work at runtime.
- **Runtime property values cannot represent templates.** The sealed `RuntimePropertyValue` hierarchy only models literals/bindings/resources/wires (`packages/xaml_runtime_loader/lib/src/runtime_parser.dart:1397–1429`), and `RuntimeWidgetFactory.resolveValue` only understands those cases (`packages/xaml_runtime_loader/lib/runtime_widget_factory.dart:344–383`). Builder-template properties (item templates, data templates, command templates) have no runtime analog.
- **`x:DataType` / adapter handshake metadata is ignored.** `RuntimeXamlWidgetState._loadDocument` (`packages/xaml_runtime_loader/lib/runtime_xaml_widget.dart:57–69`) resolves adapters using the widget’s constructor parameter, not the document. `RuntimeXamlElement.directives` (which include `x:DataType`) are never read outside the parser, so loader cannot validate mismatches or auto-select adapters for different assets.
- **Runtime diagnostics lack file/line context.** The loader throws `ArgumentError`s as soon as it spots an issue but never captures `XamlLocation` the way the compile-time parser does, so runtime authoring lacks actionable spans.

## Remediation Plan
1. [ ] **Implement element registration + binding parity.** Teach the emitter to wrap `x:Name` scopes with calls to `xamlRegisterElement`/`xamlUnregisterElement`, and have the runtime factory do the same before/after building each `RuntimeXamlElement` so `{bind source=element ...}` finally resolves.
2. [x] **Wire attached properties through compiler and loader.** Extend `DartEmitter` to iterate `AnalyzedElement.attachedProperties`, inject helper widgets/shims per registry metadata, and update `RuntimeWidgetFactory` to apply `RuntimeAttachedProperty` values before invoking the constructor.
3. [ ] **Fix runtime directive orchestration.** Rework `_wrapDirectives` so it inserts `XamlIf`/`XamlFor` results into the parent’s child list (or emits standalone widgets) instead of replacing the built widget, restoring parity with compile-time control-flow semantics.
4. [x] **Add runtime template value support.** Introduced a `RuntimeTemplateValue` that captures the child `RuntimeXamlElement` plus scope aliases, and taught `RuntimeWidgetFactory.resolveValue` to return closures compatible with `XamlTemplateBuilder`/builder arguments.
5. [x] **Derive and validate adapter handshakes from XAML.** Parse `x:DataType`/handshake metadata into `RuntimeXamlDocument`, embed the handshake signature during compile-time emission, and let `RuntimeXamlWidget` pull the correct adapter automatically (logging when XAML and provided handshake disagree).
6. [x] **Provide CLI watch/hot-reload tooling.** Added a `--watch` flag plus a debounced watcher pipeline that tracks the source XAML and registry JSONs, re-runs `_compileOnce`, and prints hot-reload instructions so Flutter authors can press `r` after each rebuild (`packages/dart2xaml/bin/dart2xaml.dart:20–340`).
7. [x] **Propagate runtime diagnostics with locations.** Capture element/attribute offsets inside `RuntimeXamlParser` (mirroring `XamlLocation`) and include them in thrown exceptions/logs so authors can resolve runtime errors without guesswork.
