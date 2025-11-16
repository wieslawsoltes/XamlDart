import 'package:dart2xaml/dart2xaml.dart';

/// Converts a [XamlLocation] into a human friendly suffix.
String describeXamlLocation(XamlLocation? location) {
  if (location == null || location == XamlLocation.unknown) {
    return '';
  }
  final buffer = StringBuffer(' (');
  if (location.uri != null) {
    buffer.write(location.uri);
    buffer.write(':');
  }
  buffer.write(location.line);
  buffer.write(':');
  buffer.write(location.column);
  buffer.write(')');
  return buffer.toString();
}
