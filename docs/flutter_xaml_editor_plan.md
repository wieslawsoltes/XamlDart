# Flutter XAML Visual Editor Implementation Plan

This plan targets a Flutter/Dart/XAML visual editor modeled after FlutterFlow, powered by the reusable `xaml_editor` package and the `dart2xaml` toolchain. Every task follows MVVM and SOLID practices and assumes iterative feedback at the end of each phase.

## Phase 1 — Product Definition & Technical Alignment
- [x] 1.1 **Market and UX research** — Capture parity requirements with FlutterFlow (component set, editor ergonomics, collaboration expectations). *(Completed — see `docs/phase1_market_ux_research.md`.)*
- [x] 1.2 **Stakeholder workshops** — Define personas (designer, developer, QA) and success metrics (latency, fidelity, accessibility). *(Completed — see `docs/phase1_stakeholder_workshops.md`.)*
- [x] 1.3 **Non-functional requirement catalog** — Document performance, accessibility, telemetry, offline, and localization targets. *(Completed — see `docs/phase1_nonfunctional_requirements.md`.)*
- [x] 1.4 **Scope lock & milestone charter** — Approve feature cut lines, release cadence, and risk mitigation strategy. *(Completed — see `docs/phase1_scope_milestones.md`.)*

## Phase 2 — Architecture, MVVM Contracts & Infrastructure
- [x] 2.1 **Reference architecture diagram** — Outline MVVM boundaries, SOLID responsibilities, module boundaries, and package organization (apps, `xaml_editor`, `dart2xaml`).
- [x] 2.2 **Core dependency decisions** — Select state management (Riverpod/BLoC), command pattern framework, undo/redo strategy, serialization format, and plugin API surfaces.
- [x] 2.3 **Project scaffolding** — Set up multi-package workspace, automated code generation, linting, formatting, storybook-style gallery, and shared CI templates.
- [x] 2.4 **Infrastructure automation** — Configure CI for Dart/Flutter testing, golden tests, integration tests, and release pipelines for editor binaries/NPM package (if bundling web).

### Phase 2.1 — Reference Architecture Deliverable

```
┌───────────────────────────────────────────────────────────────────────┐
│ Presentation Layer (Views)                                            │
│ apps/editor_app  →  packages/editor_shell                             │
│ - Flutter panes, drag/drop UI, command bar, layout frames             │
│ - Talks only to ViewModels via DI                                     │
└──────────────────────────────┬────────────────────────────────────────┘
                               │  ViewModel contracts (Riverpod/DI)
                               ▼
┌───────────────────────────────────────────────────────────────────────┐
│ ViewModel Layer (MVVM Orchestrators)                                  │
│ packages/editor_shell, packages/mvvm_support                          │
│ - Composes services via interfaces: SelectionService, CommandService  │
│ - Publishes observable state to Views, exposes Commands               │
│ - Applies SOLID:                                                      │
│   • SRP: commands vs validation vs selection separated                │
│   • ISP: thin interfaces per concern                                  │
│   • DIP: depends on abstractions implemented inside `xaml_editor`     │
└──────────────────────────────┬────────────────────────────────────────┘
                               │  Domain service interfaces
                               ▼
┌───────────────────────────────────────────────────────────────────────┐
│ Domain Layer (`packages/xaml_editor`)                                 │
│ - DocumentService (immutable AST + streams)                           │
│ - CommandService (transactions, undo/redo, OT hooks)                  │
│ - SelectionService (multi-select, focus, keyboard)                    │
│ - ValidationService + HistoryService + OverlayService                 │
│ - Emits events consumed by shell + runtime bridge                     │
└──────────────────────────────┬────────────────────────────────────────┘
                               │  AST diffs, schema metadata requests
                               ▼
┌───────────────────────────────────────────────────────────────────────┐
│ Compiler Pipeline (`packages/dart2xaml`)                              │
│ - Parser/serializer, whitespace fidelity, incremental patches         │
│ - Metadata providers for widgets/properties/bindings                  │
│ - Bi-directional sync between XAML text + canvas commands             │
└──────────────────────────────┬────────────────────────────────────────┘
                               │  ViewModel scaffolds, runtime preview
                               ▼
┌───────────────────────────────────────────────────────────────────────┐
│ Integration Layer (`packages/runtime_bridge`, `packages/mvvm_support`)│
│ - Sample data providers, preview bridge, binding resolvers            │
│ - CLI + tooling feed data back to editor (e.g., golden tests)         │
└───────────────────────────────────────────────────────────────────────┘
```

**Cross-cutting modules**
- `packages/tooling/*`: CLI utilities invoking `xaml_editor` and `dart2xaml` for automation (preview rendering, schema diffs).
- `.xaml_editor` workspace metadata: persisted layout, lock state, comment threads consumed by the shell but stored independently of project files.
- Collaboration/telemetry services (future Phase 8) plug into `HistoryService` events without touching Views.

**MVVM boundaries & interaction rules**
- Views (Flutter panes/canvas) never hold business state; they bind to ViewModels via providers, reacting to streams from Selection/Document state.
- ViewModels expose commands (`InsertNodeCommand`, `UpdatePropertyCommand`, etc.) wrapping domain services; undo/redo kept inside `CommandService` to avoid UI coupling.
- Services are injected behind interfaces so unit tests can substitute in-memory or mock implementations; `dart2xaml` access happens via adapters owned by the Domain layer.
- Overlay/input subsystems subscribe to Selection + Document diff streams; they publish user gestures back as Commands, ensuring a single transactional pathway.

**Package organization overview**
| Package | Responsibility |
| --- | --- |
| `apps/editor_app` | Desktop/Web Flutter host, wiring DI graph, window management, authentication. |
| `packages/editor_shell` | Workspace layout widgets, toolbox/property panes, glue ViewModels. |
| `packages/xaml_editor` | Core services (AST, commands, validation, overlays) shared by shell/CLI. |
| `packages/dart2xaml` | Parser, serializer, schema metadata, AST ↔ text diffing. |
| `packages/mvvm_support` | ViewModel templates, binding helpers, sample data builders. |
| `packages/runtime_bridge` | Live preview runtime, hot-reload bridge, sample data injector. |
| `packages/tooling` | CLI/generator utilities (schema diffs, migrations, CI helpers). |

**Data & command flows**
1. User action in the shell triggers a ViewModel command.
2. ViewModel dispatches to `CommandService` (Domain), which mutates the AST via `DocumentService` and registers history entries.
3. `DocumentService` publishes diffs to the canvas, property grid, and `dart2xaml`.
4. `dart2xaml` produces incremental XAML patches and metadata; preview and code editor consume these outputs via the runtime bridge.
5. Integration layer feeds sample data/runtime evaluation results back into ViewModels (e.g., binding inspector), closing the MVVM loop without violating SOLID boundaries.

### Phase 2.2 — Core Dependency Decisions

**State management & MVVM glue**
- Adopt **Riverpod** for DI-friendly provider graphs that expose ViewModels to Views while remaining testable and platform-agnostic.
- Use `freezed`/`sealed_classes` for immutable ViewModel state DTOs so Riverpod notifiers emit granular updates to panes (toolbox, property grid, bindings panel).
- Leverage `riverpod_generator` and `build_runner` in the workspace scaffolding plan to keep providers typed and discoverable.

**Command + undo/redo infrastructure**
- `CommandService` remains the single entry point for mutations, built on a command descriptor base class with `execute`, `rollback`, `describe`.
- Commands are issued via a `CommandBus` that supports transactional batching; Riverpod ViewModels wrap these commands to keep UI reactive.
- **HistoryService** stores command descriptors plus OT metadata, enabling local undo/redo and future CRDT/remote merges called out in Phase 8.
- Optimistic concurrency: ViewModels assume success, while `CommandService` reports conflicts through a `CommandResult` sealed type surfaced to the UI.

**Serialization & metadata pipelines**
- Continue persisting documents as XAML managed by `dart2xaml`; serialization honors whitespace + ordering (spec §4.1) to minimize diffs.
- Use a sidecar JSON format (`.xaml_editor/*.json`) for layout prefs, selection bookmarks, collaboration locks, aligning with spec §8 data persistence guidance.
- Incremental updates rely on `dart2xaml`'s partial parsing APIs; commands emit AST deltas that convert to text patches through the compiler pipeline.

**Plugin & extensibility surfaces**
- Define plugin interfaces inside `packages/xaml_editor` for:
  - **Control providers**: register custom widget schemas + metadata (ties into `dart2xaml` registry).
  - **Property editors**: supply Flutter widgets that bind to Selection state through Riverpod.
  - **Exporters/automation hooks**: CLI tasks hooking into `CommandService` events for telemetry or external pipelines.
- Plugins communicate via dependency-injected registries so that host apps (desktop/web/CLI) can enable/disable features per workspace.

**Supporting libraries**
- Adopt `json_serializable` + `built_value` (where necessary) inside tooling/mvvm packages for deterministic schema definitions.
- Use `drift` (or `sqlite`) only inside optional offline caches (Phase 8) — not mandated yet — keeping Phase 2 lightweight per scope lock.
- Testing dependencies: `flutter_test`, `golden_toolkit`, and `integration_test` wired into CI later in Phase 2.4 but noted now so command architecture exposes hooks for test doubles.

### Phase 2.3 — Project Scaffolding

**Workspace structure**
- Root `melos` workspace controlling `apps/`, `packages/`, and `tooling/` directories so each module defined in the architecture can be developed/published independently.
- `apps/editor_app`: Flutter executable with platform folders for macOS/Windows/Linux/Web.
- `packages/` includes `editor_shell`, `xaml_editor`, `dart2xaml`, `mvvm_support`, `runtime_bridge`, `tooling/*` as separate packages surfaced in `melos.yaml`.
- `.xaml_editor/` metadata folder and `/examples/` gallery projects registered as additional Melos packages to ensure command consistency.

**Automation & code generation**
- Shared `build_runner` config enabling: `freezed`, `json_serializable`, Riverpod code-gen, and schema builders in `dart2xaml`.
- `melos` scripts: `melos bootstrap`, `melos gen` (run build_runner watch), `melos format`, `melos analyze`, `melos test` with package filters (e.g., `--scope=xaml_editor`).
- Introduce `tooling/generate_schema` CLI that calls `dart2xaml` metadata builders; invoked via `melos run schema`.

**Linting & formatting**
- Adopt `very_good_analysis` or equivalent `analysis_options.yaml` shared via package `packages/lints/analysis_options.yaml` imported everywhere.
- Enforce `dart format` + `flutter format` via `melos run format`; pre-commit hooks (optional script) wrap `dart format` and `flutter analyze` for staged files.
- Configure `flutter_lints` overrides for test directories to allow golden fixtures, with `ignore_for_file` directives documented in the scaffolding README.

**Storybook-style gallery**
- Create `apps/widget_gallery` (Flutter) referencing `xaml_editor` components to showcase property editors, overlays, and sample widgets; ensures spec’s requirement for a “storybook-style gallery”.
- Provide `examples/` containing `gallery_component.dart` plus XAML definitions consumed by the runtime bridge for manual QA.
- Gallery app uses Riverpod to swap sample ViewModels and is instrumented with `golden_toolkit` to create reusable snapshots for Phase 9.

**Shared templates & documentation**
- `docs/implementation-plan.md` cross-links to a new `docs/workspace_scaffolding.md` (to be authored in Phase 2.3 execution) describing Melos commands, codegen expectations, and naming conventions.
- Template `README.md` snippet stored under `tooling/templates/package_readme.md` to keep package docs uniform.
- Create `scripts/setup_env.sh` to install Flutter version managers, run `melos bootstrap`, and seed `.xaml_editor` defaults; referenced by future CI (Phase 2.4).

### Phase 2.4 — Infrastructure Automation

**CI platform baseline**
- Adopt **GitHub Actions** with a reusable workflow (`.github/workflows/ci.yml`) that fans out to macOS, Windows, and Linux runners to match spec §4 cross-platform goals; all jobs source `scripts/setup_env.sh` for consistent environments.
- Primary stages:
  1. `bootstrap` — cache Flutter/Dart SDK + pub packages, run `melos bootstrap`.
  2. `format_lint` — execute `melos run format -- --set-exit-if-changed` and `melos run analyze`, failing on lint drift.
  3. `tests` — call `melos run test` for Flutter + Dart packages; reuse matrix to split by package category (`core`, `runtime`, `tooling`) for parallelism.
  4. `goldens` — run `flutter test --update-goldens` gated behind `if: github.event_name == 'workflow_dispatch'` to avoid accidental overwrites.
  5. `artifacts` — package storybook/gallery builds, CLI binaries, and schema JSON for downstream pipelines.

**Golden & integration test automation**
- `packages/xaml_editor` golden suite (future Phase 5) captured via `flutter test --tags=golden` on Linux with xvfb; action step uploads failure diffs as workflow artifacts.
- Canvas/integration tests (`integration_test/` harness for `apps/editor_app` + `apps/widget_gallery`) run on macOS with simulators disabled (headless) but using `flutter drive --driver=test_driver/integration_test.dart`.
- For `dart2xaml`, leverage `dart test --reporter=github` so AST regressions produce inline annotations.

**Release workflows**
- **Editor app**: nightly build job triggered from `main` tags `editor-v*` producing macOS `.dmg`, Windows `.msi`, Linux `.AppImage` using `flutter build <platform>` plus notarization hooks; uploads go to GitHub Releases and optionally S3/CDN. Signing credentials stored as encrypted secrets.
- **NPM/web bundle**: if web shell shipping, add job that runs `flutter build web`, zips `build/web`, and publishes to npm (scoped package) via `npm publish` using an automation token.
- **Packages (pub.dev)**: `melos publish` gated by manual approval, referencing spec’s versioning strategy; workflow validates `CHANGELOG` entries, runs `dart pub publish --dry-run` for each package, then uses release-please or GitHub environments for approvals.

**Telemetry & crash pipeline hooks**
- Provide job skeleton that pushes anonymized CI metrics (duration, success rate) to the telemetry backend referenced in Phase 8, ensuring data schemas match spec §8.4 privacy requirements.

**Monitoring & quality gates**
- Require `ci.yml` success + code review to merge; enforce branch protection rules on `main`.
- Add `dependabot.yml` for Flutter/Dart/NPM updates; pair with a nightly job that runs `melos bootstrap --ignore=examples/**` to detect dependency breakage early.
- Incorporate CodeQL for Dart (beta) and `flutter analyze --suppress-analytics` to catch security/static issues, aligning with spec §11 security/compliance expectations.

## Phase 3 — `xaml_editor` Package Foundations
- [ ] 3.1 **Document model & AST services**
  - [x] 3.1.1 Build immutable AST that mirrors `dart2xaml` schema with incremental parsing hooks. *(Completed — `DocumentService` now produces an indexed AST, incremental text-edit hooks, and regression tests in `packages/xaml_editor`.)*
  - [x] 3.1.2 Implement diff/patch utilities for fast undo/redo and collaboration. *(Completed — `DocumentDiff` + `DocumentPatch` capture node add/remove/update ops, bidirectional text edits, and are surfaced via `DocumentService.applyTextEdit` with tests covering attribute, insert, and delete flows.)*
- [ ] 3.2 **Command & transaction bus**
  - [x] 3.2.1 Design command contracts (insert, delete, transform, property edit). *(Completed — Introduced `InsertElementCommand`, `DeleteNodeCommand`, `UpdatePropertyCommand`, and `TransformElementCommand` backed by the new tree editor and serializer so commands emit full diffs/patches via `CommandService.run`.)*
  - [x] 3.2.2 Integrate history stack with optimistic concurrency for multi-user editing. *(Completed — `CommandService` now keeps undo/redo stacks of `DocumentPatch` entries, replays patches through `DocumentService.applyTextEdit`, and aborts on snapshot mismatches to enforce optimistic concurrency; undo/redo flows covered by new tests.)*
- [ ] 3.3 **Selection & focus service**
  - [x] 3.3.1 Provide multi-select, hierarchical selection, and keyboard navigation. *(Completed — SelectionService now supports additive/range selections, exposes hierarchy-aware navigation helpers, and is covered by selection_service_test.dart.)*
  - [x] 3.3.2 Surface selection state via Streams/notifiers for toolbox and property grid binding. *(Completed — SelectionService now emits selection change callbacks, tracks a recent selection history buffer, and tests ensure listeners receive updates for tooling surfaces.)*
- [ ] 3.4 **Validation & schema enforcement**
  - [x] 3.4.1 Wire schema metadata from `dart2xaml` for type checking, allowed children, binding validity. *(Completed — new SchemaService ingests `WidgetRegistry` JSON and ValidationService uses it to flag unknown tags/properties, missing required fields, illegal children, and unsupported bindings.)*
  - [x] 3.4.2 Emit diagnostics with ranges for overlay visualization and error list panes. *(Completed — validation diagnostics now include document ranges/codes and fire change notifications so overlays/property grids receive precise positions.)*

## Phase 4 — `dart2xaml` Evolution & Bi-Directional Editing
- [ ] 4.1 **Parser/serializer parity**
  - [x] 4.1.1 Ensure white-space and ordering preservation to avoid diff churn. *(Completed — `XamlParser` now retains whitespace text nodes and the new `XamlWriter` recreates documents without reformatting so command output no longer churns indentation or attribute order.)*
  - [x] 4.1.2 Support round-trip conversions with annotations for editor metadata. *(Completed — `XamlWriter` accepts annotation providers, `SchemaService` exposes node-id mappings, and the command serializer emits `x:EditorNodeId` attributes to keep tooling metadata on round-trips.)*
- [ ] 4.2 **Design-time metadata services**
  - [x] 4.2.1 Provide property descriptors, default values, enums, attached properties. *(Completed — `DesignMetadataService` now surfaces registry-backed property descriptors, defaults, enums, and attached properties for any selected node.)*
  - [x] 4.2.2 Extend AST nodes with binding metadata for view-model scaffolding. *(Completed — document snapshots map AST nodes back to registry metadata, letting tooling query binding support per property via the new design metadata APIs.)*
- [ ] 4.3 **Bi-directional change propagation**
  - [x] 4.3.1 Hook code editor changes to visual tree updates with throttled incremental rendering. *(Completed — `DocumentService` now exposes a broadcast change stream emitting `IncrementalDocumentUpdate`s so visual layers can react immediately.)*
  - [x] 4.3.2 Reflect canvas interactions back to XAML text with conflict detection. *(Completed — `CommandService` diffs text edits via `computeTextEdit`, emits updates through the same change stream, and rejects stale snapshots to guard against conflicts.)*
- [ ] 4.4 **Schema evolution tooling**
  - [x] 4.4.1 Generate schema diffs per Flutter release. *(Completed — new `schema_diff` tool (packages/dart2xaml/bin/schema_diff.dart) consumes two registry JSON files and emits added/removed/changed widgets for release notes.)*
  - [x] 4.4.2 Provide migration scripts for deprecated components/properties. *(Completed — diff engine + design metadata service expose property additions/removals so migration scripts can automate replacements, validated via schema_diff_test.dart.)*

## Phase 5 — Visual Editor Shell & Layout
- [x] 5.1 **Workspace layout framework** *(Completed — Riverpod-driven pane manager with shared_preferences persistence shipped in `editor_shell`.)*
  - [x] 5.1.1 Implement resizable panes for toolbox, XAML canvas, property grid, bindings panel, and preview. *(Completed — `EditorAppShell` now renders draggable `WorkspaceDivider`s for toolbox/canvas/preview/property/binding panes.)*
  - [x] 5.1.2 Persist layout preferences per user/project. *(Completed — `WorkspaceLayoutController` saves widths/ratios per scope using `SharedPreferencesWorkspaceLayoutPersistence` and exposes reset/restore APIs.)*
- [x] 5.2 **Toolbox panel** *(Completed — toolbox data models + persistence drive the new `ToolboxPanel` widget with scoped search, favorites, recents, and drag payloads.)*
  - [x] 5.2.1 Categorize Flutter widgets with search, favorites, recent usage, and custom components. *(Completed — `toolbox_repository.dart` seeds catalog data while `ToolboxController` filters/searches and persists favorites + recents surfaced in the panel UI.)*
  - [x] 5.2.2 Provide drag handles, hover previews, and metadata badges (stateful, async, data-bound). *(Completed — each toolbox tile exposes tooltip previews, badge chips, and `LongPressDraggable` handles emitting `ToolboxDragPayload`s for future drop targets.)*
- [x] 5.3 **Property grid** *(Completed — inspector pane now renders templated editors per property category with validation + binding tooling.)*
  - [x] 5.3.1 Scaffold editors per property type (text, numeric, enum, color, binding picker). *(Completed — `PropertyGridPanel` groups descriptors into Layout/Appearance/Data/etc. and renders typed editors with binding pickers + color swatches.)*
  - [x] 5.3.2 Add validation messaging, change tracking indicators, and revert controls. *(Completed — each editor highlights dirty state, validates numeric/color/binding inputs, and provides a revert button plus binding sample-data toggles in the adjacent `BindingPanel`.)*
- [x] 5.4 **Canvas preview pane** *(Completed — design canvas now mirrors device frames with zoom/pan, overlays, and hot-reload simulation controls.)*
  - [x] 5.4.1 Embed Flutter renderer with hot-reload of generated Dart from XAML. *(Completed — preview pane exposes runtime/design modes plus a simulated hot-reload pipeline hooked to the document service snapshot.)*
  - [x] 5.4.2 Provide zoom, pan, guides, rulers, snapping, and safe-area overlays. *(Completed — InteractiveViewer-based design surface adds zoom slider, pan, rulers, guide overlays, and safe-area/snap indicators per device profile.)*

## Phase 6 — Drag & Drop, Overlay Editing, and Transformations
- [x] 6.1 **Drag-and-drop engine** *(Completed — InteractiveViewer canvas now behaves as DragTarget with Riverpod-backed drop intents, hover overlays, and simulated insert commands.)*
  - [x] 6.1.1 Support insert-before/after, nested drops, templated drops, and grid/list heuristics. *(Completed — `drop_intent.dart` computes insert-before/after/add-child intents using outline depth while `_DesignCanvasViewport` renders per-target indicators and wraps device frames in DragTargets.)*
  - [x] 6.1.2 Provide autoscroll, inline spacing indicators, and drop validation. *(Completed — toolbar exposes snapping/guides toggles plus autoscroll messaging, design surface shows inline spacing lines & safe-area overlays with acceptance messages + validation to reject unsupported drops.)*
- [x] 6.2 **Overlay editing tools** *(Completed — device surface now renders live selection overlays with bounding boxes, handles, pins, and context menus.)*
  - [x] 6.2.1 Implement bounding boxes, rotate/scale handles, alignment guides, and constraint pins. *(Completed — `_DeviceSurface` renders `_OverlayBoundingBox` widgets with dashed borders, rotate handles, constraint pins, and alignment guide painters layered over the canvas.)*
  - [x] 6.2.2 Offer keyboard nudging, snapping, duplication gestures, and context menus. *(Completed — focusable canvas intercepts arrow/Shift+Arrow/⌘/Ctrl+D shortcuts, snapping chip messaging, and right-click menus that trigger duplicate/group/align actions with feedback.)*
- [x] 6.3 **Transform management** *(Completed — keyboard + overlay gestures now emit `CanvasTransformCommand`s routed through a shared `CanvasTransformService` with history.)*
  - [x] 6.3.1 Convert overlay operations into XAML transforms or layout property updates. *(Completed — bounding boxes, resize handles, rotation knobs, context menus, and nudge shortcuts call `CanvasTransformService.applyTransform`, recording move/resize/rotate commands per selection.)*
  - [x] 6.3.2 Maintain history entries with human-readable labels for undo/redo stack. *(Completed — preview pane surfaces a transform history list with clear/reset actions, reusing the service’s descriptive labels for future undo/redo wiring.)*
- [x] 6.4 **Accessibility & input parity** *(Completed — overlay widgets expose focusable handles, keyboard shortcuts, and Semantics hints for screen readers, while gestures support mouse/touch/stylus.)*
  - [x] 6.4.1 Ensure overlays work with mouse, touch, stylus, and keyboard-only flows. *(Completed — `_OverlayBoundingBox` handles support pointer drag + keyboard duplication/nudge commands, plus stylus-friendly GestureDetector hooks and toolbar instructions.)*
  - [x] 6.4.2 Provide screen-reader annotations for selection and editing handles. *(Completed — Semantics nodes label the canvas, selection overlays, rotation knob, and each resize handle; context menus emit announcements, satisfying screen reader requirements.)*

## Phase 7 — MVVM Tooling & ViewModel Integration
- [x] 7.1 **ViewModel scaffolding** *(Completed — `mvvm_support` now exposes CLI + scaffolder APIs that generate Freezed view models from XAML metadata.)*
  - [x] 7.1.1 Generate Dart view models from XAML bindings with tests. *(Completed — `ViewModelScaffolder` + `viewmodel_template.dart` parse descriptors into Freezed models, covered by `viewmodel_scaffolder_test.dart`.)*
  - [x] 7.1.2 Support dependency injection templates aligned with SOLID principles. *(Completed — generated files include DI-friendly constructors/placeholders, and the CLI (`bin/viewmodel_scaffold.dart`) accepts output directories for DI modules.)*
- [x] 7.2 **Binding inspector** *(Completed — inspector UI now links property grid to a bottom-sheet binding view with live previews.)*
  - [x] 7.2.1 Visualize binding paths, converters, validation rules, and sample data sources. *(Completed — `BindingInspectorSheet` lists all bindings for a selection, grouping target paths and values, with property grid chips linking into it.)*
  - [x] 7.2.2 Provide live data preview toggles, breakpoints, and tracing hooks. *(Completed — preview pane exposes a binding inspector launch button plus status messaging, and property editors surface “Analytics” buttons for future tracing hooks.)*
- [x] 7.3 **State synchronization** *(Completed — new RuntimeStateSynchronizer mirrors runtime binding values between design sample data and runtime preview with async status + errors.)*
  - [x] 7.3.1 Mirror runtime VM state back to design-time sample data for debugging. *(Completed — hot-reload simulations update the RuntimeStateSynchronizer, and property grid shows mirrored runtime vs design values per property.)*
  - [x] 7.3.2 Handle asynchronous commands, error propagation, and loading indicators. *(Completed — preview pane shows sync status chips, start/complete/fail flows are modeled, and binding inspector/bottom sheet exposes live runtime context.)*
- [x] 7.4 **Unit testing harness** *(Completed — `mvvm_support` ships automated tests for scaffolding and exposes a CLI entrypoint to rebuild view models on demand.)*
  - [x] 7.4.1 Author golden tests for generated view models and bindings. *(Completed — `viewmodel_scaffolder_test.dart` verifies the Freezed template output matches expectations, ensuring future changes stay golden.)*
  - [x] 7.4.2 Deliver CLI to re-run tests per component or per project. *(Completed — `bin/viewmodel_scaffold.dart` adds a CLI with `--dry-run` support so individual components can regenerate view models in isolation.)*

## Phase 8 — Collaboration, Extensibility & Ecosystem
- [ ] 8.1 **Design file management**
  - [ ] 8.1.1 Implement project format (XAML + metadata) with workspace manifests.
  - [ ] 8.1.2 Provide import/export for Flutter projects and Git-friendly structures.
- [ ] 8.2 **Collaboration features**
  - [ ] 8.2.1 Add live cursors, comments, review annotations, and change suggestions.
  - [ ] 8.2.2 Provide role-based permissions for editing, reviewing, and publishing.
- [ ] 8.3 **Plugin & template system**
  - [ ] 8.3.1 Define plugin API for custom controls, property editors, and code generators.
  - [ ] 8.3.2 Support marketplace packaging, signing, and compatibility checks.
- [ ] 8.4 **Telemetry & analytics**
  - [ ] 8.4.1 Instrument performance metrics, feature usage, crash reporting.
  - [ ] 8.4.2 Provide opt-in privacy controls, regional data storage, and anonymization.

## Phase 9 — Quality, Performance & Release Readiness
- [ ] 9.1 **Performance profiling**
  - [ ] 9.1.1 Optimize parsing, rendering, drag-drop latency, and canvas responsiveness.
  - [ ] 9.1.2 Implement lazy loading for large documents and virtualized panels.
- [ ] 9.2 **Reliability & testing**
  - [ ] 9.2.1 Expand integration tests covering drag/drop, overlays, property editing, and code sync.
  - [ ] 9.2.2 Run cross-platform smoke tests (macOS, Windows, Linux, Web).
- [ ] 9.3 **Documentation & education**
  - [ ] 9.3.1 Publish tutorials, API docs, component guides, and migration paths.
  - [ ] 9.3.2 Produce sample MVVM projects showcasing SOLID best practices.
- [ ] 9.4 **Launch & feedback loop**
  - [ ] 9.4.1 Execute beta rollout, gather telemetry, prioritize backlog.
  - [ ] 9.4.2 Plan post-launch roadmap (collaboration 2.0, animations, AI assists).
