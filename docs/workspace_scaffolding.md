# Workspace Scaffolding Guide

This document describes the XamlDart monorepo layout, common tooling, and workflows introduced in Phase 2.3 of the Flutter XAML editor plan.

## Directory Layout

| Path | Description |
| --- | --- |
| `apps/editor_app` | Flutter shell that hosts the production editor experience and wires DI providers. |
| `apps/widget_gallery` | Storybook-style gallery showcasing property editors, overlays, and runtime bridge scenarios. |
| `examples/7gui_app` | Existing sample kept for regression testing; registered inside Melos. |
| `examples/gallery_component` | Self-contained example combining XAML assets with the runtime bridge for manual QA. |
| `packages/dart2xaml` | Compiler services, builders, and metadata emitters. |
| `packages/xaml_editor` | Core domain services (Document, Command, Selection, Validation). |
| `packages/editor_shell` | Shared widgets + ViewModels for the Flutter host applications. |
| `packages/mvvm_support` | Helpers for ViewModel scaffolding, bindings, and sample data. |
| `packages/runtime_bridge` | Runtime preview glue translating AST output into live Flutter widgets. |
| `packages/lints` | Shared lint package consumed via `package:xaml_editor_lints/analysis_options.yaml`. |
| `packages/tooling/generate_schema` | CLI for running dart2xaml schema generation as part of CI or Melos scripts. |
| `tooling/xaml_preview_host` | Legacy preview application kept for parity testing (still managed by Melos). |
| `.xaml_editor/` | Workspace metadata persisted outside source-controlled documents. |
| `scripts/` | Dev-setup scripts (`setup_env.sh`). |

## Melos Workflow

```bash
# Install deps + link local packages
melos run bootstrap

# Format and analyze everything before committing
melos run format
melos run analyze

# Regenerate code (freezed/json_serializable/riverpod/etc.)
melos run gen

# Watch for changes while iterating on editors
melos run gen:watch

# Execute unit/widget tests where available
melos run test

# Produce the latest schema metadata artifacts for dart2xaml consumers
melos run schema
```

> The `melos.yaml` file scopes commands to Flutter or Dart packages depending on whether they declare a Flutter SDK dependency, which keeps CLI tools speedy by avoiding unnecessary invocations.

## Code Generation & Builders

- Shared `build.yaml` configures:
  - `freezed|freezed` to run ahead of `json_serializable|json_serializable` so generated models always include JSON helpers.
  - `riverpod_generator|riverpod` to enforce `camelCase` provider names for consistent DI usage.
  - `dart2xaml|xaml_builder` to emit schema artifacts into `build/schemas`, aligning with tooling requirements for the property grid and binding inspector.
- `melos run gen` executes `dart run build_runner build --delete-conflicting-outputs` for every package that declares a `build_runner` dependency.
- `melos run gen:watch` keeps generators active while iterating on the editor shell or runtime bridge.

## Linting & Formatting

- `packages/lints` exports `package:xaml_editor_lints/analysis_options.yaml`, which includes Very Good Analysis plus additional strictness (strict casts/inference, relative imports, etc.).
- Every Dart/Flutter package adds a dev dependency on `xaml_editor_lints` and includes the shared options file.
- `melos run format` ( `dart format --fix .` ) and `melos run analyze` ( `flutter analyze` + `dart analyze` ) keep the entire workspace consistent; CI will call these scripts in Phase 2.4.

## Gallery & Examples

- `apps/widget_gallery` references the `examples/gallery_component` data set to demonstrate property editors, overlays, and runtime updates backed by the runtime bridge.
- `examples/gallery_component/assets` houses sample XAML plus metadata consumed during demo scenarios.
- New gallery stories live in `apps/widget_gallery/lib/stories/**` and should prefer Riverpod providers to stay aligned with MVVM contracts.

## Setup Automation

Run `scripts/setup_env.sh` on a new machine to:
1. Optionally configure Flutter via `fvm use stable` if FVM is installed.
2. Activate Melos globally (`dart pub global activate melos`).
3. Ensure `.xaml_editor/workspace_defaults.json` exists with baseline pane layouts.
4. Run `melos run bootstrap`, `melos run schema`, and `melos run gen`.
5. Finish with formatting and analysis to validate the environment.

## Templates

- `tooling/templates/package_readme.md` contains a README seed for new packages; update placeholders and keep badges consistent.
- Additional templates (issue, PR) remain under `.github/` and will be refreshed in Phase 2.4 when CI automation lands.
