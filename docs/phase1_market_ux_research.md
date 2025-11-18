# Phase 1.1 — Market & UX Research

This report executes task 1.1 of the implementation plan and aligns with the requirements captured in `docs/flutter_xaml_editor_spec.md`.

## 1. Research Objectives
1. Document FlutterFlow’s end-to-end feature surface (widgets, editing model, data integrations, deployment, collaboration).
2. Translate those findings into parity requirements for the Flutter XAML visual editor powered by `xaml_editor` and `dart2xaml`.
3. Capture UX heuristics that must be reflected in our tri-pane layout (toolbox, XAML canvas, property grid/binding panel) and MVVM workflows.

## 2. Competitive Benchmark — FlutterFlow
| Area | FlutterFlow Capabilities | Implications for Flutter XAML Editor |
| --- | --- | --- |
| Visual builder | Drag-and-drop canvas with stack/grid/flex layouts, responsive breakpoints, snapping, device frames, overlay handles | Match real-time canvas overlays per spec §5.4/§6 with device presets and snapping; ensure `xaml_editor` overlay services support rotate/scale guides. |
| Widget library | 100+ Flutter widgets (core Material/Cupertino/layout, charts, media, interactions) plus custom widget packaging | Provide comprehensive widget metadata from `dart2xaml`; toolbox categories, search, favorites, custom components (spec §5.2 & §8.3). |
| Component reuse | Custom components, templates, cloning, wrap/unwrap actions | Implement component registry stored in `.xaml_editor/`, commands in `xaml_editor` for wrap/convert operations. |
| Logic/state | Visual actions editor (navigation, CRUD, authentication), state management (local/global/app), conditions, loops | Binding inspector (spec §7), command palette for MVVM actions, preview of state mutations; ensure view models support async commands. |
| Data integration | Connectors for Firebase/Firestore, Supabase, REST, Algolia, Twilio, GraphQL; query builder; mock data | Provide sample data designer, connectors via `mvvm_support` and code-gen; integrate binding picker and runtime preview toggles. |
| Animation & effects | Prebuilt animations, custom Lottie, transitions, gestures | Support animation metadata in AST with property editors, preview toggles, timeline overlay (future). |
| Collaboration | Multi-user editing, comments, version history, permissions | Plan CRDT-backed `CommandService`, comment annotations, role-based access (spec §8.2). |
| Testing/preview | Live preview, device emulation, shareable preview links, QA handoff exports | Provide hot-reload preview, device breakpoints, export/preview CLI. |
| Deployment | One-click deploy to web/mobile stores, code export (Flutter project), GitHub sync | Provide clean Dart export, integration with Flutter CLI, project manifest for Git workflows. |
| Monetization/ecosystem | Marketplace templates, integration store, pricing tiers with usage caps | Encourage plugin/template marketplace alignment; instrumentation for usage metrics. |

## 3. Supplemental Market Signals
- **Appsmith/Supernova/BuildShip** highlight the demand for extensible schema-driven editors with plugin ecosystems and live data previews. Position `xaml_editor` as reusable core so additional hosts (IDE plugin, CLI) can adopt it.
- **Design-to-code tools (Figma to Flutter)** emphasize alignment between design overlays and generated code; our overlay system should emit readable XAML that maps to Flutter constructs without surprises.
- **Enterprise buyers** expect audit logs, SSO, on-prem deployments; inform telemetry/access planning in later phases.

## 4. UX Pillars Derived from Research
1. **Immediate Feedback** — Canvas interactions must reflect property edits under 100 ms; require incremental AST updates and preview hot-reload (spec §5.4, §4.3).
2. **Predictable Layout Editing** — Provide clear drop targets, layout badges (Row/Column/Stack) and inline hints; overlay service must mirror FlutterFlow’s alignment guides.
3. **Context-rich Property Editing** — Property grid shows grouped sections with inline validation, binding indicators, and revert-to-default buttons, matching FlutterFlow’s inspector ergonomics.
4. **Data-aware Workflows** — Binding inspector needs sample data toggles, query builders, and error surfacing similar to FlutterFlow’s action editor.
5. **Collaboration-first** — Comments, presence indicators, locking and version history need to be core, not add-ons; data model must store annotations in AST nodes.

## 5. Feature Parity Checklist
| Category | FlutterFlow Reference | Requirement |
| --- | --- | --- |
| Workspace layout | Left toolbox, central canvas + overlays, right inspector, bottom run console | Implement tri-pane layout with dockable panels per spec §5.1. |
| Drag & drop | Freeform drag, autoscroll, wrap suggestions, inline preview | Build drag pipeline (spec §6.1) with drop validation and wrap/unwrap actions. |
| Device responsiveness | Breakpoints for phone/tablet/web, orientation toggles | Provide preview controls with preset viewports; store settings per project. |
| Widgets & components | Material/Cupertino, charts, lists, tabs, nav, dialogs, forms | Ensure `dart2xaml` metadata includes all Flutter widgets + ability to add custom packages. |
| Data & APIs | Firestore, REST, Supabase, authentication, queries, caching | Provide connectors via MVVM layer; XAML bindings represent data sources; property grid includes request builders. |
| Logic builder | Action flows (on tap, on load), navigation graph, state toggles | MVVM command definitions, action editor overlay, view model scaffolding (spec §7.1). |
| Animations | Predefined transitions, custom curves, timeline editing | Provide property editors for animations + preview toggles; plan timeline overlay for future parity. |
| Collaboration | Live cursors, comments, version control integration | CRDT-based selection/command streams, comment service, Git-friendly exports. |
| Export/deploy | Flutter project export, native/web deploy, GitHub sync | Offer CLI/export pipeline, integrate with Flutter build, maintain clean Dart output from `dart2xaml`. |

## 6. Component & Resource Inventory
- **Layout**: Container, Row, Column, Stack, Grid, ListView, PageView, Slivers, Responsive wrappers.
- **Navigation**: AppBar, BottomNavigationBar, NavigationRail, Drawer, TabBar, Router configs.
- **Inputs**: TextField, FormField, Slider, Switch, Checkbox, Radio, File picker.
- **Media & Display**: Image, VideoPlayer, Lottie, Chart widgets, Hero animations.
- **Data Visuals**: Charts, DataTables, custom cards with repeaters.
- **Feedback**: Dialogs, SnackBars, Tooltips, Progress indicators.
- **Bindings**: Async data sources, converters, validators, derived state.
- **Utilities**: Localization strings, theme tokens, design tokens mapping to Flutter ThemeData.

## 7. Collaboration & Growth Expectations
- Multi-user presence with per-node locks + optional soft locks.
- Comment threads tied to AST node IDs plus canvas ranges.
- Version history snapshots referencing Git commits or internal timeline.
- Template marketplace enabling organizations to share components and best practices.

## 8. Outcomes & Next Steps
1. Feature parity matrix approved; feed into requirement catalog (task 1.3).
2. UX pillars documented; inform architecture decisions for drag/drop and property grid services.
3. Provide research packet to stakeholders before workshops (task 1.2) so personas and metrics can build on these findings.
