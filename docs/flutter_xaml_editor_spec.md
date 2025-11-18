# Flutter XAML Visual Editor — Technical Specification

## 1. Product Overview & Goals
- Deliver a Flutter/Dart visual designer that mirrors FlutterFlow’s feature surface (toolbox, interactive canvas, property grid, responsive simulation, data binding, collaboration) while persisting UI in XAML produced/consumed by `dart2xaml`.
- Provide reusable `xaml_editor` package powering document editing, AST services, selection, commands, and layout tooling so the editor shell (desktop/web) can embed it directly.
- Enforce MVVM and SOLID: UI framed as Views, `xaml_editor` services as Models, ViewModels orchestrate commands/state, dependency injection isolates infrastructure.

## 2. Architecture & Module Boundaries
| Layer | Responsibilities | Key Packages |
| --- | --- | --- |
| Presentation (Flutter app) | Shell chrome, workspace panes, drag/drop UI, property editors, previews | `apps/editor_app`, `packages/editor_shell` |
| Domain (`xaml_editor`) | AST, document graph, command bus, selection, validation, undo/redo, overlays | `packages/xaml_editor` |
| Compiler pipeline | Parse/emit XAML ↔ Dart, metadata services | `packages/dart2xaml` |
| Integration | ViewModel scaffolding, sample data, runtime preview glue | `packages/mvvm_support`, `packages/runtime_bridge` |

### 2.1 MVVM Contracts
- **View**: Flutter widgets rendering panes; depend on ViewModels only.
- **ViewModel**: Provides observable state, exposes Commands, uses dependency injection to access `xaml_editor` services.
- **Model**: AST nodes, schema metadata, selection state sealed classes.
- Apply SOLID: interface segregation for services (`SelectionService`, `DocumentCommandService`), single responsibility (drag-drop vs overlays), dependency inversion (ViewModel depends on abstractions).

## 3. `xaml_editor` Package Design
### 3.1 Core Services
1. `DocumentService`
   - Maintains immutable AST tree referencing parsed XAML.
   - Offers transactional edits through command bus.
   - Publishes change streams for canvas, property grid, and text editor.
2. `CommandService`
   - Defines commands (insert, remove, reorder, transform, property edit, binding edit).
   - Supports batching transactions, optimistic concurrency, conflict detection.
3. `SelectionService`
   - Stores primary selection, multi-selection, ancestor chain.
   - Exposes event streams for overlays, property grid, toolbox, breadcrumbs.
4. `ValidationService`
   - Consumes schema metadata from `dart2xaml` to produce diagnostics.
5. `HistoryService`
   - Undo/redo stacks referencing command descriptors; integrates with collaboration locking.

### 3.2 AST Representation
- Nodes typed per Flutter widget, referencing attributes, attached properties, bindings.
- Maintain document order via double-linked structures for fast insert/remove.
- Support node annotations for editor metadata (lock state, breakpoints, comments).
- Provide diff engine returning node-level ops for preview updates and text sync.

### 3.3 API Surface
- Public API organized into mixins/interfaces enabling host apps to reuse services (e.g., CLI, IDE plugin).
- JSON-RPC friendly wrappers expose services for future remote editors.

## 4. `dart2xaml` Enhancements
### 4.1 Parsing & Serialization
- Round-trip fidelity: preserve whitespace, comments, attribute ordering.
- Partial parsing: update subtree by offset range for fast code-editor sync.
### 4.2 Metadata Providers
- Widget registry describing constructor params, property types, layout constraints, default values, binding applicability.
- Converter registry for enum names, color formats, gradient builders.
### 4.3 Bi-directional Editing
- Change routing: Code editor edits create AST deltas -> `xaml_editor` -> canvas updates.
- Canvas edits convert to AST deltas -> `dart2xaml` -> text patch; conflict resolution via range mapping.

## 5. UI Shell Layout & Interaction Model
### 5.1 Layout
- Tri-pane layout inspired by FlutterFlow: left toolbox, center canvas + overlay, right property/binding grid; bottom optional timeline/errors; top command bar + breadcrumbs.
- Pane manager supports drag-to-dock, collapse, detach into floating windows.
- Layout persisted per user/workspace with JSON snapshots.
### 5.2 Toolbox
- Searchable categorized list of widgets, custom components, data sources.
- Drag handles emit `ToolboxDragPayload` describing widget type, template options, initial bindings/sample data.
### 5.3 Property Grid & Binding Panel
- Templated editors generated from metadata; dynamic sections (Layout, Appearance, Data, Behaviors, Accessibility).
- Binding picker browsing ViewModel tree, sample data sources, converters; shows validation state inline.
### 5.4 Canvas & Preview
- Render live Flutter preview from generated Dart; embed device frames (phone, tablet, desktop), orientation toggles, breakpoints.
- Canvas overlay intercepts pointer events, uses layered `Stack` for bounding boxes, guidelines, selection halos.
- Provide dual-mode: Design canvas (interactive overlays) and Runtime preview (locked, running sample data).

## 6. Drag-and-Drop & Overlay System
### 6.1 Drag Pipeline
1. Start drag -> create `DragContext` with source descriptor.
2. Hover targets compute `DropIntent` via layout heuristics (e.g., Column vs Stack).
3. Drop -> convert to command sequence (insert node, set defaults, update selection).
4. Visual feedback via inline insertion bars, highlight allowed targets, display rejection states with tooltips.
### 6.2 Overlay Components
- `SelectionOverlay`: bounding boxes, handles, anchor points; supports multi-select operations.
- `TransformOverlay`: rotate, scale, skew, reposition; outputs property updates or transform nodes.
- `GuideOverlay`: alignment guides, spacing markers, pixel distances.
- `ContextualToolbar`: quick actions (duplicate, wrap with container, align, convert to component).
### 6.3 Interaction Rules
- Snap to grid/rulers; definable increments.
- Keyboard shortcuts for align/distribute, send-to-back/front, grouping.
- Touch support: two-finger pan/zoom, hold for context menu, Apple Pencil tilt for rotation.

## 7. MVVM & ViewModel Tooling
- ViewModel templates generated per page/component with `@freezed` or similar for immutability.
- Command palette to add properties, commands, sample data sets; updates XAML bindings automatically.
- Sample data designer with mock REST/Firestore/SQL connectors; returns JSON -> typed models -> XAML data contexts.
- Runtime preview uses dependency injection to swap between sample data and real data sources.

## 8. Data Persistence & File Structure
- Project root contains:
  ```
  project.xamlproj
  /views/<view>.xaml
  /viewmodels/<view>_vm.dart
  /assets/...
  ```
- Metadata folder `.xaml_editor/` storing layout preferences, component registry, breakpoints; ignored in production builds.
- Files remain Git-friendly, human-readable; commands executed produce minimal diffs via AST diffing.

## 9. Collaboration & Extensibility
- Realtime collaboration powered by CRDT or operational transforms layered on `CommandService`.
- Comment model references node IDs and ranges; UI shows avatars, comment threads.
- Plugin API: register control packages, property editor widgets, exporters (e.g., design tokens).
- Marketplace manifest describes dependencies, compatibility, icons, categories.

## 10. Testing, Telemetry & Performance
- Automated tests:
  - AST round-trip tests per widget/component.
  - Golden tests for property grid editors and overlays.
  - Integration tests simulating drag/drop and bi-directional edits.
- Performance budgets: canvas interactions <16ms frame, parsing <50ms for 2k-line files, undo/redo <20ms.
- Telemetry: track latency, command usage, crashes; implement opt-in, anonymization, per-region storage.

## 11. Security & Compliance
- Sandboxed plugin execution with capability filtering.
- Signed projects/templates; manifest validation before loading.
- Audit logging for enterprise tenants (who edited what, when).

## 12. Deployment Considerations
- Deliver as Flutter desktop app (macOS, Windows, Linux) and Flutter web build using same codebase.
- Provide CLI for automation (render previews, run design checks).
- Versioning strategy: semantic versioning for `xaml_editor` and `dart2xaml`, with compatibility matrix maintained in docs.
