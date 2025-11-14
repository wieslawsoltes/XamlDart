/// A small interface the runtime uses to interact with your ViewModel.
abstract class FxBindingAdapter<TVm> {
  ValueListenable<dynamic>? listen(TVm vm, String path);
  dynamic get(TVm vm, String path);
  void set(TVm vm, String path, dynamic value);
  void call(TVm vm, String methodName, [List<dynamic> args = const []]);
}
