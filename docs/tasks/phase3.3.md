# Phase 3.3 Subtasks

1. Analyzer/Parser
   - Recognize `<x:If>` and `<x:For>` as directives.
   - Validate attributes (`test`, `items`, `as`, `index`) and emit synthetic metadata.
2. Runtime helpers
   - Implement `XamlIf`, `XamlFor`, `XamlDataTemplate`, `XamlItemsControl`.
   - Support template builder closures, optional caching, and axis selection.
3. Codegen
   - Update emitter to generate child slots for directives.
   - Wire template contexts when emitting builder closures (in progress via `TemplatePropertyValue`).
4. Sample/Docs
   - `<x:If>` and `<x:For>` are live in `examples/7gui_app` (counter history list).
   - `docs/runtime.md` documents builder syntax and binding semantics.
