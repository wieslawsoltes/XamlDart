# Xaml Editor Experience Roadmap

This document breaks down the work required to deliver “full” IDE support (Go to Definition, Find References, IntelliSense, diagnostics) for both VS Code and IntelliJ/Rider. Each phase lists the tasks that build on the XamlDart registry + source-map infrastructure.

## Phase 1 – Source-Map Navigation (VS Code first)

1. **Map ingestion**
   - [x] Teach the VS Code extension to locate the sibling `*.xaml.dart.map` file whenever a `.xaml.dart` candidate is resolved (same folder + configured search paths).
   - [x] Define a `SourceMapIndex` that parses the JSON spans (`xamlStart`, `xamlEnd`, `dartStart`, `dartEnd`) and supports efficient lookups by XAML offset.

2. **Go to Definition**
   - [x] Update `XamlDefinitionProvider` to translate the caret position inside XAML into a map entry via the new index.
   - [x] Jump to the precise range in the generated `.xaml.dart` file instead of the top-level class.
   - [x] Handle fallbacks (missing map, stale offsets) by logging diagnostics and defaulting to the file header.

3. **Document sync**
   - [x] Watch for `.xaml.dart` / `.xaml.dart.map` rebuilds and refresh the cached index automatically.
   - [x] Expose a command (`XamlDart: Refresh Source Maps`) for manual invalidation.

## Phase 2 – References & Reverse Mapping

1. **Find References**
   - [x] Add a `DefinitionProvider` counterpart that, given a `.xaml.dart` span, finds all XAML locations referencing it.
   - [x] Wire a VS Code `ReferenceProvider` that leverages the reverse lookup for: generated widget functions, named elements, and binding adapters.

2. **Peek/Highlight integration**
   - [x] Integrate with VS Code’s Peek Definition and Highlight APIs so symbol navigation works in both directions (XAML ↔ Dart).
   - [x] Surface graceful messages when no mapping exists (e.g., synthetic widgets).

3. **Telemetry / logging**
   - [ ] Track missing map entries, mismatched offsets, or parsing errors in the XamlDart output channel to aid debugging.

## Phase 3 – IntelliSense & Completion Depth

1. **Tag / attribute completion enhancements**
   - [ ] Extend completion data to include binding-specific metadata (e.g., suggest `path=` values from the ViewModel adapter).
   - [ ] Offer IntelliSense for directive attributes (`x:If.test`, `x:For.items`, `x:VisualState` names) using schema information.

2. **Binding IntelliSense**
   - [ ] Parse the generated `.adapter.dart` files to list available properties, commands, and listennables.
   - [ ] When typing `{bind path=` or `{wire method=`, feed those lists into completion and hover tooltips.

3. **Namespace helpers**
   - [ ] Auto-insert `xmlns` declarations when completing a tag from a namespace that isn’t imported yet.
   - [ ] Provide quick-fixes for unknown prefixes (lookup via registry).

## Phase 4 – Diagnostics & Quick Fixes

1. **Registry-driven validation**
   - [ ] Emit diagnostics for unknown tags/attributes using `WidgetRegistryIndex`.
   - [ ] Flag missing required attributes and incompatible types (string literal supplied where widget child is expected).

2. **Binding diagnostics**
   - [ ] Warn when `{bind path=...}` references a property that doesn’t exist in the ViewModel adapter.
   - [ ] Highlight unused `x:Name` entries or duplicated names.

3. **Quick fixes**
   - [ ] Offer code actions to add missing attributes, wrap literals in `{val ...}`, or insert the correct namespace prefix.

## Phase 5 – IntelliJ/Rider Parity

1. **Source-map navigation**
   - [ ] Port the map loader/indexer to Kotlin and hook it into a `GotoDeclarationHandler`.
   - [ ] Provide reverse references and “Find Usages” integration using the same data.

2. **Completion + diagnostics**
   - [ ] Implement IntelliSense contributors backed by `WidgetRegistryService` (tags, attributes, bindings).
   - [ ] Reuse the diagnostic rules from Phase 4 via shared JSON/serialized schema.

3. **UI polish**
   - [ ] Add settings UI to configure registry/generated paths.
   - [ ] Surface preview/.preview.json status directly inside the editor gutter or tool window.

## Phase 6 – Testing & Tooling

1. **Automated tests**
   - [ ] VS Code: add integration tests (via `vscode-test`) covering Go to Definition, references, completion, and diagnostics.
   - [ ] IntelliJ: add functional tests (LightPlatform) for navigation and annotators.

2. **Continuous validation**
   - [ ] Introduce CI jobs that run the editor test suites on every PR.
   - [ ] Gate releases of the extensions on passing editor checks + Flutter preview smoke tests.

3. **Documentation**
   - [ ] Update `docs/editor-roadmap.md` as tasks complete.
   - [ ] Produce how-to guides (VS Code + IntelliJ) detailing the new features, keyboard shortcuts, and troubleshooting steps.
