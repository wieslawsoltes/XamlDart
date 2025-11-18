import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;

Map<String, String> describeProperties(
    List<dart2xaml.PropertyNode> properties) {
  final result = <String, String>{};
  for (final property in properties) {
    result[property.name] = describeValue(property.value);
  }
  return result;
}

Map<String, String> describeDirectives(
    List<dart2xaml.DirectiveNode> directives) {
  final result = <String, String>{};
  for (final directive in directives) {
    result[directive.name] = describeValue(directive.value);
  }
  return result;
}

String describeValue(dart2xaml.XamlValue value) {
  if (value is dart2xaml.LiteralValue) {
    return value.text;
  }
  if (value is dart2xaml.ExpressionValue) {
    return value.expression;
  }
  if (value is dart2xaml.BindingValue) {
    return '{bind ${value.binding.path}}';
  }
  if (value is dart2xaml.ResourceValue) {
    return '{res ${value.key}}';
  }
  if (value is dart2xaml.WireValue) {
    final args =
        value.arguments.isEmpty ? '' : ' args=${value.arguments.join(',')}';
    return '{wire method=${value.methodName}$args}';
  }
  if (value is dart2xaml.AnimationValue) {
    return '{anim ${value.timeline}}';
  }
  if (value is dart2xaml.TriggerValue) {
    return '{Trigger state=${value.state}}';
  }
  return value.toString();
}
