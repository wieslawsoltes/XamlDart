import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'ui/counter.xaml.adapter.dart';
import 'ui/counter.xaml.dart';
import 'ui/temperature_converter.xaml.adapter.dart';
import 'ui/temperature_converter.xaml.dart';
import 'ui/timer.xaml.adapter.dart';
import 'ui/timer.xaml.dart';
import 'viewmodels/counter_vm.dart';
import 'viewmodels/temperature_converter_vm.dart';
import 'viewmodels/timer_vm.dart';
import 'runtime/runtime_loader_demo.dart';

void main() {
  runApp(const SevenGuiApp());
}

class SevenGuiApp extends StatelessWidget {
  const SevenGuiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: DemoListPage(),
    );
  }
}

class DemoListPage extends StatelessWidget {
  const DemoListPage({super.key});

  static final List<_DemoEntry> demos = [
    _DemoEntry(
      title: 'Counter',
      description: 'Increment/decrement a simple counter.',
      pageBuilder: (_) => DemoHost<CounterVM>(
        title: 'Counter',
        createVm: CounterVM.new,
        adapter: const CounterVMBindingAdapter(),
        builder: (context, vm) => UiCounterPage(vm: vm),
      ),
    ),
    _DemoEntry(
      title: 'Temperature Converter',
      description: 'Adjust Celsius/Fahrenheit values in sync.',
      pageBuilder: (_) => DemoHost<TemperatureConverterVM>(
        title: 'Temperature Converter',
        createVm: TemperatureConverterVM.new,
        adapter: const TemperatureConverterVMBindingAdapter(),
        builder: (context, vm) => UiTemperatureConverterPage(vm: vm),
      ),
    ),
    _DemoEntry(
      title: 'Timer',
      description: 'Start/stop/reset a ticking timer.',
      pageBuilder: (_) => DemoHost<TimerVM>(
        title: 'Timer',
        createVm: TimerVM.new,
        adapter: const TimerVMBindingAdapter(),
        builder: (context, vm) => UiTimerPage(vm: vm),
      ),
    ),
    _DemoEntry(
      title: 'Runtime Counter (Loader)',
      description: 'Loads Counter XAML at runtime and inspects bindings.',
      pageBuilder: (_) => const RuntimeLoaderDemo(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('7GUIs Samples')),
      body: ListView.separated(
        itemCount: demos.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final demo = demos[index];
          return ListTile(
            title: Text(demo.title),
            subtitle: Text(demo.description),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: demo.pageBuilder),
              );
            },
          );
        },
      ),
    );
  }
}

class _DemoEntry {
  const _DemoEntry({
    required this.title,
    required this.description,
    required this.pageBuilder,
  });

  final String title;
  final String description;
  final WidgetBuilder pageBuilder;
}

class DemoHost<TVm extends ChangeNotifier> extends StatefulWidget {
  const DemoHost({
    required this.title,
    required this.createVm,
    required this.adapter,
    required this.builder,
    super.key,
  });

  final String title;
  final TVm Function() createVm;
  final BindingAdapter<TVm> adapter;
  final Widget Function(BuildContext context, TVm vm) builder;

  @override
  State<DemoHost<TVm>> createState() => _DemoHostState<TVm>();
}

class _DemoHostState<TVm extends ChangeNotifier> extends State<DemoHost<TVm>> {
  late final TVm vm = widget.createVm();

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BindingScope<TVm>(
      vm: vm,
      adapter: widget.adapter,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Builder(
          builder: (innerContext) => widget.builder(innerContext, vm),
        ),
      ),
    );
  }
}
