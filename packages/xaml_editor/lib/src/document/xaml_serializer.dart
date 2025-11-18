import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;

typedef ElementAnnotationProvider = Map<String, String>? Function(
  dart2xaml.ElementNode node,
);

class XamlSerializer {
  const XamlSerializer({
    this.indent = '  ',
    this.preserveWhitespace = false,
    this.annotationProvider,
  });

  final String indent;
  final bool preserveWhitespace;
  final ElementAnnotationProvider? annotationProvider;

  String serializeDocument(
    dart2xaml.XamlDocument document, {
    ElementAnnotationProvider? annotationProvider,
  }) {
    final writer = dart2xaml.XamlWriter(
      indent: indent,
      preserveWhitespace: preserveWhitespace,
      elementAnnotationProvider: annotationProvider ?? this.annotationProvider,
    );
    return writer.writeDocument(document);
  }
}
