# XamlDart Implementation Plan

Implementation runbooks, Melos commands, and workspace conventions referenced throughout this plan are documented in `docs/workspace_scaffolding.md`.

1. [ ] **Phase 1 – Flutter-First XAML Dialect & Registry**
   1.1 [x] Lock down the Flutter-first XAML grammar, namespaces (`urn:flutter`, `urn:fx`), markup extensions (`{bind}`, `{wire}`, `{res}`, `{val}`, `{anim}`), and metadata tags (`x:Class`, `x:DataType`, `x:Name`, `x:If`, `x:For`).
   1.2 [x] Define a versioned Widget Registry schema (YAML/JSON) that maps tag names to Dart constructors, parameters, default values, const eligibility, and attached-property shims (e.g., `Grid.row`).
   1.3 [x] Create a strongly-typed IR/AST model that captures elements, property bindings, control flow nodes, and directives for both compile-time (`dart2xaml`) and runtime pipelines.
   1.4 [x] Document how idiomatic Flutter APIs (ValueListenable, ThemeExtensions, Navigator 2.0, Material widgets) map onto the XAML surface and publish it under `docs/dialect.md`.
   1.5 [x] Provide authoring guidance/examples based on the conceptual XAML snippets (bindings, events, templates) to ensure parity with the design document.

2. [ ] **Phase 2 – `dart2xaml` Compile-Time Compiler & Codegen**
   2.1 [x] Scaffold the `packages/dart2xaml` package with the parser (package:xml), AST builders, registry ingestion, and error-reporting utilities.
   2.2 [x] Implement type inference and property coercion (strings → Dart literals, enums, Theme references) with const folding and compile-time validation.
   2.3 [x] Build the binding analyzer that rewrites `{bind}` / `{wire}` / `{val}` nodes into strongly-typed binding descriptors referencing generated ViewModel accessors.
   2.4 [x] Design the IR → Dart emitter that produces const-friendly widget trees, splits subtrees to minimize rebuild scopes, and injects Keys for every `x:Name`.
   2.5 [x] Generate ViewModel adapters (ChangeNotifier/ValueListenable/Synchronous controller drivers) to avoid `dart:mirrors` and support hot reload rebuilds.
   2.6 [x] Integrate with `build_runner` and `source_gen` so that `*.xaml` files automatically emit `*.xaml.dart` (or `*.fx.g.dart`) artifacts referenced by app code.
   2.7 [x] Ship a CLI front-end (`bin/dart2xaml.dart`) capable of single-shot compilation, watch mode, and emitting diagnostics compatible with IDE “Problems” panes.
   2.8 [x] Wire Flutter hot reload: ensure generated code references partial files so rebuilding XAML during `flutter run --hot` refreshes widgets without app restarts.

3. [ ] **Phase 3 – Runtime Library (`packages/xaml_runtime`)**
   3.1 [x] Implement a lightweight runtime with `BindingContext`, `InheritedVm`, and `BindingAdapter` interfaces for ValueListenable/ChangeNotifier/Riverpod/Signals.
   3.2 [x] Provide resource dictionaries with `{StaticResource}` + `{DynamicResource}`, ThemeExtension integration, and change notifications via InheritedWidget.
   3.3 [x] Add runtime helpers for `x:If`, `x:For`, `DataTemplate`, `ItemsControl`, and builder caching (hoisting const widgets, memoizing template closures). (Subtasks: directive support in analyzer, runtime closures, sample update)
   3.4 [x] Support commands (execute + canExecute listenables) and event routing wrappers (`Notification`-based) for Flutter-friendly routed events semantics.
   3.5 [x] Deliver trigger/visual-state helpers that translate property/data triggers into animated style deltas backed by AnimationController/Tween factories.
   3.6 [x] Document runtime integration points (how generated widgets import/use `xaml_runtime`) and ship reference docs under `docs/runtime.md`.

4. [ ] **Phase 4 – Runtime XAML Loader (`packages/xaml_runtime_loader`)**
   4.1 [x] Build a runtime parser using `package:xml` that reuses the registry metadata and value converters from `dart2xaml`.
   4.2 [x] Implement a secure binding adapter handshake (generated per ViewModel) so runtime loading can bind without reflection yet remain type-safe.
   4.3 [x] Allow loading from assets/network/strings with caching, diagnostics, and fallback to compile-time widgets when available.
4.4 [x] Expose a `RuntimeXamlWidget` that hosts dynamically loaded trees and integrates with hot reload by refreshing when source assets change.
4.5 [x] Provide sample code demonstrating runtime loading + bindings (based on the concept-text prototype) and document best-practice guardrails.
4.6 [x] Harden the runtime loader to handle the full XAML surface (visual states, triggers, resources, templated children, directives) and share as much codegen/runtime infrastructure as possible with the compile-time pipeline so parity features stay in sync.
4.7 [ ] Teach the runtime parser/factory to respect child/list slot metadata (named children, multiple lists, property elements) and cover it with regression tests so builders map widgets to the same properties as compile-time output.
4.8 [x] Bring runtime binding parity by handling `{wire}`, `{res}`, commands, and template locals through a generic `RuntimeWidgetFactory<TVm>` so event handlers, resources, and multi-VM projects behave identically to compile-time.
4.9 [x] Reintroduce shared widget-host entries (e.g., `FxPage`) into the canonical registry, implement the promised `RuntimeXamlWidget`, and expand the runtime demo to exercise Page roots, events, and resources to prove parity.

5. [ ] **Phase 5 – Tooling & Developer Experience**
   5.1 [ ] Publish VS Code/IntelliJ extensions leveraging the registry schema for completion, hover tooltips, go-to definition (XAML ↔ generated Dart), and linting.
       5.1.1 [x] Ship the VS Code extension under `tooling/vscode-xamldart` (registry-driven completion/hover, diagnostics, go-to definition, reload command, configurable registry/generated paths).
       5.1.2 [ ] Build the IntelliJ plugin that surfaces the same schema-driven authoring experience (shared JSON loader, Dart analyzer integration).
           5.1.2.1 [x] Scaffold a Gradle-based IntelliJ plugin (`tooling/intellij-xamldart`) with a shared registry loader service plus bundled default schema to unblock future completion/diagnostic work.
           5.1.2.2 [ ] Expose registry path configuration inside IntelliJ settings (project-level service + UI backed by persistent state).
           5.1.2.3 [ ] Wire annotators/completion contributors that leverage `WidgetRegistryService` for tag/property validation and lookup.
           5.1.2.4 [ ] Add navigation helpers (Go to Declaration for generated `.xaml.dart` files) matching the VS Code feature set.
        5.1.3 [x] Add live preview tooling powered by the Flutter runtime + runtime loader so both IDEs can render `.xaml` edits in real time.
            5.1.3.1 [x] VS Code command + webview channel that streams active documents, theme info, registry payloads, and `.preview.json` design data into the shared Flutter preview host.
            5.1.3.2 [x] IntelliJ tool window backed by JCEF that reuses the preview web assets, listens for editor/document events, and mirrors the same messaging protocol.
   5.2 [ ] Add a `dart2xaml analyze` command that checks for unreachable bindings, unknown resources, or missing ViewModel adapters during CI.
   5.3 [x] Implement source maps (XAML span → Dart line) enabling stack traces and DevTools to point back to `.xaml` files. (`dart2xaml` now emits `.xaml.dart.map` JSON files describing every element mapping, and the Dart emitter captures generated line/column metadata.)
   5.4 [ ] Provide templates/snippets plus schema-driven validation for markup extensions and layout attributes.
   5.5 [ ] Automate documentation generation (docs/api, cookbook-style walkthroughs) including conceptual coverage of bindings/events/resources.

6. [ ] **Phase 6 – Testing & Quality Gates**
   6.1 [ ] Unit-test the parser, registry loader, binding analyzer, and emitter with golden AST/IR fixtures inside `packages/dart2xaml/test`.
   6.2 [ ] Write runtime tests for `xaml_runtime` (bindings, resources, triggers, command wiring) using Flutter widget tests with fake ViewModels.
   6.3 [ ] Add integration tests that compile reference `.xaml` files, run `flutter test` golden snapshots, and compare generated Dart output to expectations.
   6.4 [ ] Create CLI smoke tests for `dart2xaml` (single-shot, watch mode) and regression suites to ensure hot reload stays stable.
   6.5 [ ] Set up continuous integration workflows (GitHub Actions) covering analyzer, unit tests, Flutter golden tests, and runtime loader checks.

7. [ ] **Phase 7 – Sample Apps & 7GUIs Showcase**
   7.1 [ ] Scaffold `examples/7gui_app` with Flutter + `dart2xaml` build integration and a shared ViewModel adapter library.
   7.2 [ ] Implement XAML + ViewModel pairs for each 7GUIs task (Counter, Temperature Converter, Flight Booker, Timer, CRUD, Circle Drawer, Cells) demonstrating bindings, commands, templates, and resources.
   7.3 [ ] Add runtime-loader variants for at least two 7GUIs screens to validate the runtime pipeline.
   7.4 [ ] Provide detailed READMEs and screenshots/gifs illustrating usage, hot reload behavior, and compile-time diagnostics.
   7.5 [ ] Integrate automated UI tests (flutter_test or integration_test) that run the Counter and Timer demos to guard regressions.

8. [ ] **Phase 8 – Release & Adoption**
   8.1 [ ] Publish alpha versions of `dart2xaml`, `xaml_runtime`, and `xaml_runtime_loader` to pub.dev with changelog + migration notes.
   8.2 [ ] Produce onboarding docs (getting started, FAQ, troubleshooting) and cross-link from README.
   8.3 [ ] Create issue templates/roadmap tracking parity features (DataGrid, animations, triggers) and invite community contributions.
   8.4 [ ] Monitor feedback, iterate on ergonomics, and schedule beta/stable milestones with criteria grounded in test/sample coverage.
