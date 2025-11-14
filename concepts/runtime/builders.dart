Widget _buildScaffold(BuildContext ctx, FxNode n, FxBuildScope scope) {
  final reg = FxRuntime.registry; // global or injected
  PreferredSizeWidget? appBar;
  Widget? body;

  // Children by tag (simple pattern)
  for (final c in n.children) {
    if (c.tag == 'AppBar') appBar = _buildAppBar(ctx, c, scope) as PreferredSizeWidget;
    else body ??= buildWithRegistry(ctx, c, scope, reg);
  }

  return Scaffold(appBar: appBar, body: body);
}

Widget _buildAppBar(BuildContext ctx, FxNode n, FxBuildScope scope) {
  final titleAttr = n.attrs['title'];
  if (titleAttr != null) {
    final expr = parseExpr(titleAttr);
    if (expr is FxBind) {
      final l = scope.adapter.listen(scope.vm, expr.path) ?? scope.vm as Listenable;
      return AppBar(
        title: AnimatedBuilder(
          animation: l as Listenable,
          builder: (_, __) => Text('${scope.adapter.get(scope.vm, expr.path)}'),
        ),
      );
    } else if (expr is FxConst) {
      return AppBar(title: Text(expr.raw));
    }
  }
  // Fallback to children
  final reg = FxRuntime.registry;
  return AppBar(title: n.children.isEmpty ? const SizedBox() : buildWithRegistry(ctx, n.children.first, scope, reg));
}

Widget _buildText(BuildContext ctx, FxNode n, FxBuildScope scope) {
  final dataAttr = n.attrs['data'] ?? '';
  final expr = parseExpr(dataAttr);
  TextStyle? style;
  final styleAttr = n.attrs['style'];
  if (styleAttr != null) {
    // very small style decoder; extend as needed
    if (styleAttr.contains('fontSize')) {
      final num = RegExp(r'fontSize\s*:\s*(\d+(\.\d+)?)').firstMatch(styleAttr);
      if (num != null) style = TextStyle(fontSize: double.parse(num.group(1)!));
    }
  }

  if (expr is FxBind) {
    final l = scope.adapter.listen(scope.vm, expr.path);
    if (l != null) {
      return ValueListenableBuilder(
        valueListenable: l,
        builder: (_, v, __) => Text('$v', style: style),
      );
    }
    // Not a ValueListenable -> re-render on vm ChangeNotifier (if vm is one)
    if (scope.vm is Listenable) {
      return AnimatedBuilder(
        animation: scope.vm as Listenable,
        builder: (_, __) => Text('${scope.adapter.get(scope.vm, expr.path)}', style: style),
      );
    }
  }
  // Const
  return Text(expr is FxConst ? expr.raw : '${scope.adapter.get(scope.vm, (expr as FxBind).path)}', style: style);
}

Widget _buildElevatedButton(BuildContext ctx, FxNode n, FxBuildScope scope) {
  VoidCallback? onPressed;
  final onPressedAttr = n.attrs['onPressed'];
  if (onPressedAttr != null) {
    final expr = parseExpr(onPressedAttr);
    if (expr is FxWire) onPressed = () => scope.adapter.call(scope.vm, expr.method);
  }

  // Enabled binding (optional)
  bool? enabledConst;
  ValueListenable<dynamic>? enabledListenable;
  final enabledAttr = n.attrs['enabled'];
  if (enabledAttr != null) {
    final e = parseExpr(enabledAttr);
    if (e is FxBind) {
      enabledListenable = scope.adapter.listen(scope.vm, e.path);
    } else if (e is FxConst) {
      enabledConst = (e.raw.toLowerCase() == 'true');
    }
  }

  // Child
  Widget child = const SizedBox.shrink();
  if (n.children.isNotEmpty) {
    child = buildWithRegistry(ctx, n.children.first, scope, FxRuntime.registry);
  } else if (n.attrs['child'] case final s?) {
    final e = parseExpr(s);
    child = Text(e is FxConst ? e.raw : '');
  }

  // If enabled is bound, wrap to rebuild enabled state
  if (enabledListenable != null) {
    return ValueListenableBuilder(
      valueListenable: enabledListenable!,
      builder: (_, dynamic v, __) => ElevatedButton(
        onPressed: (v == true) ? onPressed : null,
        child: child,
      ),
    );
  }
  return ElevatedButton(onPressed: (enabledConst == false) ? null : onPressed, child: child);
}

Widget _buildRow(BuildContext ctx, FxNode n, FxBuildScope scope) =>
    Row(children: _children(ctx, n, scope, FxRuntime.registry));

Widget _buildColumn(BuildContext ctx, FxNode n, FxBuildScope scope) =>
    Column(children: _children(ctx, n, scope, FxRuntime.registry));

Widget _buildPadding(BuildContext ctx, FxNode n, FxBuildScope scope) {
  final pad = _attr<EdgeInsets>(n, 'padding', parse: FxDecode.edgeInsets) ?? EdgeInsets.zero;
  final child = n.children.isEmpty
      ? const SizedBox.shrink()
      : buildWithRegistry(ctx, n.children.first, scope, FxRuntime.registry);
  return Padding(padding: pad, child: child);
}

Widget _buildExpanded(BuildContext ctx, FxNode n, FxBuildScope scope) {
  return Expanded(child: n.children.isEmpty
      ? const SizedBox.shrink()
      : buildWithRegistry(ctx, n.children.first, scope, FxRuntime.registry));
}

Widget _buildTextField(BuildContext ctx, FxNode n, FxBuildScope scope) {
  // Support TwoWay via text
  final textAttr = n.attrs['text'];
  TextEditingController? controller;
  ValueChanged<String>? onChanged;

  if (textAttr != null) {
    final e = parseExpr(textAttr);
    if (e is FxBind) {
      final initial = '${scope.adapter.get(scope.vm, e.path)}';
      controller = scope.controllerFor(e.path, initial: initial);
      if (e.twoWay) {
        onChanged = (s) => scope.adapter.set(scope.vm, e.path, s);
      }
    } else if (e is FxConst) {
      controller = TextEditingController(text: e.raw);
    }
  }

  return TextField(controller: controller, onChanged: onChanged);
}
