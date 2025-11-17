# XamlDart VS Code Extension

Authoring helpers for the Flutter-first XAML dialect shipped in this repository.

## Features

- Registry-driven tag and attribute completions for `.xaml` files, including attached properties and bundle directives (`x:If`, `x:For`, resources, visual states, etc.).
- Hover tooltips that describe the matching Flutter widget, property types, and directive metadata.
- Go to Definition jumps from markup to the generated `.xaml.dart` file (class or `build*` factory) and hunts for the matching symbol.
- Real-time diagnostics for unknown tags/properties before running `dart2xaml`.
- Command palette entry (`XamlDart: Reload Widget Registry`) for long-running sessions.
- Flutter-powered live preview (`XamlDart: Open Preview`) that streams the active `.xaml` document, registry metadata, and optional `.preview.json` design-time data into a webview backed by the shared preview host.

## Getting Started

```bash
cd tooling/vscode-xamldart
npm install
npm run compile
```

Launch VS Code with `F5` (Run Extension) to load the extension from source. The compiled output lives in `dist/`.

## Configuration

All settings live under the `xamlDart` namespace:

| Setting | Description |
| --- | --- |
| `xamlDart.registry.paths` | Additional registry JSON files (absolute, workspace-relative, or `package:` URIs). Leave empty to use the bundled Flutter core registry. |
| `xamlDart.generated.searchPaths` | Extra folders that may host generated `.xaml.dart` files. Paths are resolved relative to the workspace root and mirror the source tree layout. |
| `xamlDart.logging.level` | Controls verbosity for the “XamlDart” output channel. |

### Live preview helpers

Run **XamlDart: Open Preview** to open a preview panel for the active `.xaml` file. Changes are pushed as you type, including unsaved edits. The preview webview reads optional companions next to your markup:

| File | Purpose |
| --- | --- |
| `<name>.xaml.preview.json` or `<name>.preview.json` | Provides design-time data/commands for the preview VM (`values`, `listenableValues`, `commands`). |

Each panel keeps its own copy of the currently loaded registries, so updating `xamlDart.registry.paths` triggers a silent rebuild before the next update.

## Packaging

The extension is plain TypeScript compiled with `npm run compile`. `vsce package` (once installed globally) can package `dist/` for distribution.

On environments that are still on Node 16, `vsce` needs a few Web API polyfills. Use the bundled helper when packaging:

```bash
cd tooling/vscode-xamldart
npm run compile
NODE_OPTIONS="--require ./scripts/node-polyfills.js" npx vsce@1.99.0 package
```

The command produces `xamldart-vscode-<version>.vsix` ready for manual installation.
