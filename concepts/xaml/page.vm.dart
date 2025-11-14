class CounterVM with ChangeNotifier {
  final count = ValueNotifier<int>(0);
  final canDecrement = ValueNotifier<bool>(false);
  final nameController = TextEditingController();
  final emailController = TextEditingController();

  String get title => 'Count ${count.value}';
  bool get showEmail => emailController.text.isNotEmpty;

  void increment() {
    count.value++;
    canDecrement.value = count.value > 0;
    notifyListeners(); // for title/showEmail
  }

  void decrement() {
    if (count.value == 0) return;
    count.value--;
    canDecrement.value = count.value > 0;
    notifyListeners();
  }
}
