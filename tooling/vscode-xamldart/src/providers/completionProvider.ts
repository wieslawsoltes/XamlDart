import * as vscode from 'vscode';
import {
  DirectiveAttributeDefinition,
  DirectiveAttributeMetadata,
  FX_ATTRIBUTES,
  FX_DIRECTIVES,
  FX_NAMESPACE_URI,
} from '../directives';
import { RegistryService, WidgetEntry, PropertyMetadata } from '../registryService';
import { getNamespaceContext, getPrefixesForUri } from '../utils/namespaces';
import { getCompletionContext, XamlCompletionContext } from '../utils/completionContext';

export class XamlCompletionProvider implements vscode.CompletionItemProvider {
  constructor(private readonly registry: RegistryService) {}

  provideCompletionItems(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): vscode.ProviderResult<vscode.CompletionItem[]> {
    const context = getCompletionContext(document, position);
    if (!context) {
      return undefined;
    }
    const namespaceContext = getNamespaceContext(document);
    if (context.kind === 'tag') {
      return this.provideTagItems(document, position, context, namespaceContext);
    }
    return this.provideAttributeItems(document, position, context, namespaceContext);
  }

  private provideTagItems(
    _document: vscode.TextDocument,
    position: vscode.Position,
    context: Extract<XamlCompletionContext, { kind: 'tag' }>,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ): vscode.CompletionItem[] {
    const items: vscode.CompletionItem[] = [];
    const index = this.registry.getIndex();
    const namespaceToPrefix = new Map<string, string | undefined>();
    namespaceContext.prefixToUri.forEach((uri, prefix) => {
      if (!uri) {
        return;
      }
      if (!namespaceToPrefix.has(uri)) {
        namespaceToPrefix.set(uri, prefix === '' ? undefined : prefix);
      }
    });
    const defaultUri = namespaceContext.defaultNamespaceUri ?? index.defaultNamespace;
    if (defaultUri && !namespaceToPrefix.has(defaultUri)) {
      namespaceToPrefix.set(defaultUri, undefined);
    }
    if (!namespaceToPrefix.size && index.defaultNamespace) {
      namespaceToPrefix.set(index.defaultNamespace, undefined);
    }
    const uniqueLabels = new Set<string>();
    namespaceToPrefix.forEach((prefix, uri) => {
      const entries = index.listByNamespace(uri);
      for (const entry of entries) {
        const label = prefix ? `${prefix}:${entry.tag}` : entry.tag;
        if (uniqueLabels.has(label)) {
          continue;
        }
        uniqueLabels.add(label);
        items.push(this.createTagItem(label, entry));
      }
    });
    const fxPrefixes = getPrefixesForUri(namespaceContext, FX_NAMESPACE_URI);
    const directivePrefix = fxPrefixes[0] ?? 'x';
    for (const directive of FX_DIRECTIVES) {
      const label = `${directivePrefix}:${directive.name}`;
      if (uniqueLabels.has(label)) {
        continue;
      }
      uniqueLabels.add(label);
      const item = new vscode.CompletionItem(label, vscode.CompletionItemKind.Class);
      item.detail = directive.summary;
      item.insertText = label;
      item.documentation = new vscode.MarkdownString(directive.summary);
      items.push(item);
    }
    const replaceLength = context.partialTag.length;
    const range = new vscode.Range(
      position.translate(0, -replaceLength),
      position,
    );
    for (const item of items) {
      item.range = range;
    }
    return items;
  }

  private provideAttributeItems(
    _document: vscode.TextDocument,
    position: vscode.Position,
    context: Extract<XamlCompletionContext, { kind: 'attribute' }>,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ): vscode.CompletionItem[] {
    const items: vscode.CompletionItem[] = [];
    const index = this.registry.getIndex();
    const namespaceUri = context.tagPrefix
      ? namespaceContext.prefixToUri.get(context.tagPrefix)
      : namespaceContext.defaultNamespaceUri ?? index.defaultNamespace;
    if (namespaceUri) {
      const widget = index.lookup(context.tagName, namespaceUri);
      if (widget) {
        this.appendWidgetAttributeItems(items, widget, context);
      }
    }
    if (namespaceUri === FX_NAMESPACE_URI) {
      const directive = FX_DIRECTIVES.find((entry) => entry.name === context.tagName);
      if (directive?.attributes) {
        this.appendDirectiveAttributes(items, directive.attributes, context, namespaceContext);
      }
    }
    this.appendGeneralDirectiveAttributes(items, context, namespaceContext);
    const replaceLength = context.attributePrefix.length;
    const range = new vscode.Range(
      position.translate(0, -replaceLength),
      position,
    );
    for (const item of items) {
      if (!item.range) {
        item.range = range;
      }
    }
    return items;
  }

  private appendWidgetAttributeItems(
    items: vscode.CompletionItem[],
    widget: WidgetEntry,
    context: Extract<XamlCompletionContext, { kind: 'attribute' }>,
  ) {
    const seen = new Set<string>();
    for (const [name, metadata] of widget.properties) {
      seen.add(name);
      if (context.existingAttributes.has(name)) {
        continue;
      }
      items.push(this.createAttributeItem(name, metadata));
    }
    for (const [name, metadata] of widget.attachedProperties) {
      if (seen.has(name) || context.existingAttributes.has(name)) {
        continue;
      }
      items.push(this.createAttributeItem(name, metadata));
    }
  }

  private appendDirectiveAttributes(
    items: vscode.CompletionItem[],
    attributes: DirectiveAttributeMetadata[],
    context: Extract<XamlCompletionContext, { kind: 'attribute' }>,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ) {
    const prefixes = getPrefixesForUri(namespaceContext, FX_NAMESPACE_URI);
    const prefix = prefixes[0] ?? 'x';
    for (const attribute of attributes) {
      const label = `${prefix}:${attribute.name}`;
      if (context.existingAttributes.has(label)) {
        continue;
      }
      items.push(this.createDirectiveAttributeItem(label, attribute));
    }
  }

  private appendGeneralDirectiveAttributes(
    items: vscode.CompletionItem[],
    context: Extract<XamlCompletionContext, { kind: 'attribute' }>,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ) {
    const prefixes = getPrefixesForUri(namespaceContext, FX_NAMESPACE_URI);
    const prefix = prefixes[0] ?? 'x';
    for (const attribute of FX_ATTRIBUTES) {
      const label = `${prefix}:${attribute.name}`;
      if (context.existingAttributes.has(label)) {
        continue;
      }
      items.push(this.createDirectiveAttributeItem(label, attribute));
    }
  }

  private createTagItem(label: string, entry: WidgetEntry): vscode.CompletionItem {
    const item = new vscode.CompletionItem(label, vscode.CompletionItemKind.Class);
    item.insertText = label;
    item.detail = entry.dartClass;
    const documentation = new vscode.MarkdownString();
    documentation.appendMarkdown(`**${entry.dartClass}**  \
${entry.importUri}`);
    if (entry.properties.size > 0) {
      const props = Array.from(entry.properties.keys()).slice(0, 6).join(', ');
      documentation.appendMarkdown(`\n\nProperties: ${props}`);
    }
    item.documentation = documentation;
    return item;
  }

  private createAttributeItem(name: string, metadata: PropertyMetadata): vscode.CompletionItem {
    const item = new vscode.CompletionItem(name, vscode.CompletionItemKind.Property);
    item.insertText = new vscode.SnippetString(`${name}="$0"`);
    const doc = new vscode.MarkdownString();
    doc.appendMarkdown(`**${metadata.type}**`);
    if (metadata.isChildProperty) {
      doc.appendMarkdown(' — Child slot');
    }
    if (!metadata.supportsBinding) {
      doc.appendMarkdown(' — Literal only');
    }
    item.documentation = doc;
    item.detail = metadata.required ? `${metadata.type} (required)` : metadata.type;
    return item;
  }

  private createDirectiveAttributeItem(
    label: string,
    metadata: DirectiveAttributeMetadata,
  ): vscode.CompletionItem {
    const item = new vscode.CompletionItem(label, vscode.CompletionItemKind.Property);
    item.insertText = new vscode.SnippetString(`${label}="$0"`);
    const details = [metadata.type, metadata.description].filter(Boolean).join(' — ');
    item.detail = details;
    return item;
  }
}
