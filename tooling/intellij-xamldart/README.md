# XamlDart IntelliJ Plugin (WIP)

This module bootstraps an IntelliJ IDEA plugin that mirrors the registry-driven services implemented in the VS Code extension. The current focus is a shared registry loader, a Flutter-powered live preview surface, and scaffolding that other contributors can build completion, inspection, and diagnostic features on top of.

## Project Layout

- `build.gradle.kts` / `settings.gradle.kts` – Gradle + Kotlin DSL build using `org.jetbrains.intellij` and Kotlin 1.9 on JVM 17.
- `src/main/resources/assets/default-registry.json` – Bundled fallback registry (copied from `packages/dart2xaml`).
- `WidgetRegistryService` – Project-level service that merges user-supplied registry specs, provides lookup APIs, and logs loading failures.
- `preview/` – `XamlPreviewPanel`, `XamlPreviewManager`, and `XamlPreviewToolWindowFactory` drive the new “Xaml Preview” tool window backed by JCEF and the shared Flutter preview host (`src/main/resources/preview` + `webview/previewPanel.js`).

## Building Locally

Use the bundled wrapper:

```bash
cd tooling/intellij-xamldart
JAVA_HOME=$HOME/.jdks/jdk-17.0.8.1+1/Contents/Home ./gradlew buildPlugin
```

The resulting ZIP lives under `build/distributions/` and can be installed via *Settings → Plugins → Gear → Install Plugin from Disk*. A locally installed JDK 17 is required because the plugin targets IntelliJ’s 2023+ toolchain.

## Live Preview

Open the **Xaml Preview** tool window (View → Tool Windows → Xaml Preview) to mirror the active `.xaml` editor in real time. The preview panel streams document text, IntelliJ’s current UI theme (light/dark), and optional design-time data defined next to your markup:

| File | Purpose |
| --- | --- |
| `<name>.xaml.preview.json` or `<name>.preview.json` | Supplies preview-only view-model values, listenables, and commands (same schema as the VS Code extension). |

Edits propagate as you type, and the panel reuses the same Flutter preview host artifacts as VS Code for parity.

## Next Steps

1. Register the registry service as a `CompletionContributor` / `Annotator` to surface tag/attribute diagnostics similar to VS Code.
2. Add persistent application-level settings so users can configure registry paths per project, mirroring `xamlDart.registry.paths`.
3. Share additional utilities (namespace parsing, generated file lookup) so go-to-declaration and highlighting features can reuse the same metadata.
4. Silence the Kotlin stdlib warning by aligning with IntelliJ’s bundled `kotlin-stdlib` (see Gradle verification output).
