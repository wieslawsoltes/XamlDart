class FxRuntime {
  static final FxRegistry registry = FxRegistry();

  static Widget fromXaml({
    required String xaml,
    required Object viewModel,
    required FxBindingAdapter adapter,
  }) {
    final root = parseXamlToNodeTree(xaml);
    final scope = FxBuildScope(vm: viewModel, adapter: adapter);
    return _FxRuntimeWidget(root: root, scope: scope);
  }
}

class _FxRuntimeWidget extends StatelessWidget {
  const _FxRuntimeWidget({required this.root, required this.scope});
  final FxNode root;
  final FxBuildScope scope;

  @override
  Widget build(BuildContext context) {
    return buildWithRegistry(context, root, scope, FxRuntime.registry);
  }
}
