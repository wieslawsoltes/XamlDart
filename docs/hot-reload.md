# Flutter Hot Reload with XamlDart

1. Run the XAML generator in watch mode:
   ```bash
   flutter pub run build_runner watch --delete-conflicting-outputs
   ```
2. In another terminal, start your Flutter app (e.g., macOS target):
   ```bash
   flutter run -d macos lib/main.dart
   ```
3. Edit a `.xaml` file (such as `examples/7gui_app/lib/ui/counter.xaml`). The watch process regenerates the corresponding `.xaml.dart`, and Flutter hot reload automatically refreshes the UI.
4. Trigger manual hot reload (`r`) if needed. Because the generated Dart is part of the main bundle, the UI updates without restarting the app.

This workflow was validated in `examples/7gui_app`: running `build_runner watch` and `flutter run -d macos lib/main.dart` updates the counter screen live when XAML or ViewModel changes.
