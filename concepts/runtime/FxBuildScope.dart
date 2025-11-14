typedef FxBuildFn = Widget Function(BuildContext, FxNode, FxBuildScope);

class FxBuildScope {
  FxBuildScope({required this.vm, required this.adapter});
  final Object vm;
  final FxBindingAdapter adapter;
  final Map<String, TextEditingController> _controllers = {};

  TextEditingController controllerFor(String path, {String initial = ''}) {
    return _controllers.putIfAbsent(path, () {
      final c = TextEditingController(text: initial);
      return c;
    });
  }
}

class FxRegistry {
  final Map<String, FxBuildFn> _builders = {};

  FxRegistry() {
    register('Scaffold', _buildScaffold);
    register('AppBar', _buildAppBar);
    register('Text', _buildText);
    register('ElevatedButton', _buildElevatedButton);
    register('Row', _buildRow);
    register('Column', _buildColumn);
    register('Padding', _buildPadding);
    register('Expanded', _buildExpanded);
    register('TextField', _buildTextField);
    // add more as needed
  }

  void register(String tag, FxBuildFn fn) => _builders[tag] = fn;
  FxBuildFn? operator [](String tag) => _builders[tag];
}

// Helpers
T? _attr<T>(FxNode n, String name, {T? Function(String)? parse}) {
  final v = n.attrs[name];
  if (v == null) return null;
  return parse != null ? parse(v) : v as T?;
}
List<Widget> _children(BuildContext ctx, FxNode n, FxBuildScope scope, FxRegistry reg) =>
  [for (final c in n.children) buildWithRegistry(ctx, c, scope, reg)];

Widget buildWithRegistry(BuildContext ctx, FxNode node, FxBuildScope scope, FxRegistry reg) {
  final fn = reg[node.tag];
  if (fn == null) throw ArgumentError('Unknown tag: ${node.tag}');
  return fn(ctx, node, scope);
}
