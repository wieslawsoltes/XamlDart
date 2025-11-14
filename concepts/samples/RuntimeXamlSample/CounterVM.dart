class CounterVM with ChangeNotifier {
  final count = ValueNotifier<int>(0);
  final canDecrement = ValueNotifier<bool>(false);
  final name = ValueNotifier<String>('');
  String get title => 'Count ${count.value}';

  void increment() {
    count.value++;
    canDecrement.value = count.value > 0;
    notifyListeners(); // for title
  }
  void decrement() {
    if (count.value == 0) return;
    count.value--;
    canDecrement.value = count.value > 0;
    notifyListeners();
  }
}

class CounterBindingAdapter extends FxBindingAdapter<CounterVM> {
  @override
  ValueListenable<dynamic>? listen(CounterVM vm, String path) {
    switch (path) {
      case 'count': return vm.count;
      case 'canDecrement': return vm.canDecrement;
      case 'name': return vm.name;
      // Derived getters like `title` aren’t ValueListenables. Listen to vm as a whole if needed.
    }
    return null;
  }

  @override
  dynamic get(CounterVM vm, String path) {
    switch (path) {
      case 'title': return vm.title;
      case 'count': return vm.count.value;
      case 'canDecrement': return vm.canDecrement.value;
      case 'name': return vm.name.value;
    }
    throw ArgumentError('Unknown path: $path');
  }

  @override
  void set(CounterVM vm, String path, dynamic value) {
    switch (path) {
      case 'name': vm.name.value = value as String; return;
      default: throw ArgumentError('Path not settable or unknown: $path');
    }
  }

  @override
  void call(CounterVM vm, String methodName, [List args = const []]) {
    switch (methodName) {
      case 'increment': vm.increment(); return;
      case 'decrement': vm.decrement(); return;
      default: throw ArgumentError('Unknown method: $methodName');
    }
  }
}
