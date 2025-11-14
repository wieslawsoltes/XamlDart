import 'package:xml/xml.dart';

class FxNode {
  FxNode(this.tag, this.attrs, this.children);
  final String tag;
  final Map<String, String> attrs;
  final List<FxNode> children;
}

FxNode parseXamlToNodeTree(String xaml) {
  final doc = XmlDocument.parse(xaml);
  XmlElement root = doc.rootElement;
  FxNode build(XmlElement e) => FxNode(
        e.name.local,
        {
          for (final a in e.attributes)
            if (a.name.local != 'xmlns' && !a.name.local.startsWith('xmlns:'))
              a.name.local: a.value,
        },
        [for (final c in e.children.whereType<XmlElement>()) build(c)],
      );
  return build(root);
}
