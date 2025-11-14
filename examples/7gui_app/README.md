# 7GUIs Counter Demo

This sample showcases the full XamlDart pipeline:

1. Update `lib/ui/counter.xaml` and run `flutter pub run build_runner watch` to regenerate `counter.xaml.dart`.
2. Launch the app with `flutter run lib/main.dart`.
3. The generated widget uses the view-model defined in `lib/viewmodels/counter_vm.dart`.

The generated file `lib/ui/counter.xaml.dart` is produced by the `dart2xaml` builder, proving that `.xaml` → `.xaml.dart` compilation works end-to-end.
