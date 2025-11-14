# XamlDart Build Runner Integration

To generate Dart code from `.xaml` files automatically, add `dart2xaml` as a dev dependency and configure `build_runner`:

```yaml
# pubspec.yaml (excerpt)
dev_dependencies:
  build_runner: ^2.4.10
  dart2xaml:
    path: ../packages/dart2xaml

flutter:
  assets:
    - assets/registry/flutter_core.json
```

Create a `build.yaml` entry (already shipped in `dart2xaml`) and run:

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

Every `lib/**.xaml` file produces a sibling `*.xaml.dart` containing a Dart function (e.g., `buildCounterPage`) that you can import into your app code. Hot reload works because `build_runner watch` regenerates the Dart file on save.
