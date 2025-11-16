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

Every `lib/**.xaml` file produces a sibling `*.xaml.dart`. When the markup includes `x:Class`, the generator emits a typed `StatelessWidget` (e.g., `UiCounterPage`) with a strongly typed `vm` field inferred from `x:DataType` (`package:app/viewmodels/foo_vm.dart#FooVM`). Without `x:Class`, the output falls back to a `buildFoo(BuildContext, vm)` helper. Hot reload still works because `build_runner watch` regenerates the Dart file on save.
