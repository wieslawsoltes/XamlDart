import * as vscode from 'vscode';
import { FX_ATTRIBUTES, FX_DIRECTIVES, FX_NAMESPACE_URI } from '../directives';
import { RegistryService, PropertyMetadata } from '../registryService';
import { getNamespaceContext } from '../utils/namespaces';
import { scanStartTags, TagToken, AttributeToken } from '../utils/tagScanner';

export class XamlHoverProvider implements vscode.HoverProvider {
  constructor(private readonly registry: RegistryService) {}

  provideHover(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): vscode.ProviderResult<vscode.Hover> {
    const namespaceContext = getNamespaceContext(document);
    const tokens = scanStartTags(document);
    const token = tokens.find((entry) => entry.range.contains(position));
    if (!token) {
      return undefined;
    }
    if (token.nameRange.contains(position)) {
      return this.hoverForTag(token, namespaceContext);
    }
    const attribute = token.attributes.find((attr) => attr.range.contains(position));
    if (attribute) {
      return this.hoverForAttribute(token, attribute, namespaceContext);
    }
    return undefined;
  }

  private hoverForTag(
    token: TagToken,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ): vscode.Hover | undefined {
    const index = this.registry.getIndex();
    const namespaceUri = token.prefix
      ? namespaceContext.prefixToUri.get(token.prefix)
      : namespaceContext.defaultNamespaceUri ?? index.defaultNamespace;
    if (!namespaceUri) {
      return undefined;
    }
    if (namespaceUri === FX_NAMESPACE_URI) {
      const directive = FX_DIRECTIVES.find((entry) => entry.name === token.name);
      if (!directive) {
        return undefined;
      }
      const markdown = new vscode.MarkdownString();
      markdown.appendMarkdown(`**${token.prefix ?? 'x'}:${directive.name}**  \\\n${directive.summary}`);
      if (directive.attributes?.length) {
        markdown.appendMarkdown('\n\nAttributes:');
        for (const attribute of directive.attributes) {
          const line =
            '\n- `' +
            attribute.name +
            '`' +
            (attribute.required ? ' (required)' : '') +
            ' — ' +
            (attribute.description ?? '');
          markdown.appendMarkdown(line);
        }
      }
      return new vscode.Hover(markdown, token.nameRange);
    }
    const widget = index.lookup(token.name, namespaceUri);
    if (!widget) {
      return undefined;
    }
    const markdown = new vscode.MarkdownString();
    markdown.appendMarkdown(`**${widget.dartClass}**  \\\n${widget.importUri}`);
    markdown.appendMarkdown(`\n\nNamespace: ${namespaceUri || '(default)'}`);
    if (widget.properties.size) {
      markdown.appendMarkdown('\n\nProperties:');
      let count = 0;
      for (const [name, metadata] of widget.properties) {
        const line =
          '\n- `' +
          name +
          '` (' +
          metadata.type +
          (metadata.required ? ', required' : '') +
          ')';
        markdown.appendMarkdown(line);
        count++;
        if (count >= 6) {
          const remaining = widget.properties.size - count;
          if (remaining > 0) {
            markdown.appendMarkdown(`\n- …and ${remaining} more`);
          }
          break;
        }
      }
    }
    return new vscode.Hover(markdown, token.nameRange);
  }

  private hoverForAttribute(
    token: TagToken,
    attribute: AttributeToken,
    namespaceContext: ReturnType<typeof getNamespaceContext>,
  ): vscode.Hover | undefined {
    const index = this.registry.getIndex();
    const tagNamespace = token.prefix
      ? namespaceContext.prefixToUri.get(token.prefix)
      : namespaceContext.defaultNamespaceUri ?? index.defaultNamespace;
    if (tagNamespace === FX_NAMESPACE_URI) {
      const directive = FX_DIRECTIVES.find((entry) => entry.name === token.name);
      const directiveAttr = directive?.attributes?.find((entry) => entry.name === attribute.name);
      if (directiveAttr) {
        const markdown = new vscode.MarkdownString();
        markdown.appendMarkdown(`**${attribute.name}**${directiveAttr.required ? ' (required)' : ''}`);
        if (directiveAttr.type) {
          markdown.appendMarkdown(` — ${directiveAttr.type}`);
        }
        if (directiveAttr.description) {
          markdown.appendMarkdown(`\n\n${directiveAttr.description}`);
        }
        return new vscode.Hover(markdown, attribute.range);
      }
    }
    if (attribute.prefix) {
      const attributeUri = namespaceContext.prefixToUri.get(attribute.prefix);
      if (attributeUri === FX_NAMESPACE_URI) {
        const general = FX_ATTRIBUTES.find((entry) => entry.name === attribute.name);
        if (general) {
          const markdown = new vscode.MarkdownString();
          markdown.appendMarkdown(`**${attribute.prefix}:${general.name}**`);
          if (general.description) {
            markdown.appendMarkdown(`\n\n${general.description}`);
          }
          return new vscode.Hover(markdown, attribute.range);
        }
      }
    }
    if (!tagNamespace) {
      return undefined;
    }
    const widget = index.lookup(token.name, tagNamespace);
    if (!widget) {
      return undefined;
    }
    const metadata = widget.properties.get(attribute.name) ?? widget.attachedProperties.get(attribute.name);
    if (!metadata) {
      return undefined;
    }
    return new vscode.Hover(this.describeProperty(metadata), attribute.range);
  }

  private describeProperty(metadata: PropertyMetadata): vscode.MarkdownString {
    const markdown = new vscode.MarkdownString();
    markdown.appendMarkdown(`**${metadata.type}**${metadata.required ? ' — required' : ''}`);
    const flags: string[] = [];
    if (metadata.isChildProperty) {
      flags.push('child slot');
    }
    if (!metadata.supportsBinding) {
      flags.push('literal');
    }
    if (!metadata.supportsExpression) {
      flags.push('no expressions');
    }
    if (flags.length) {
      markdown.appendMarkdown(`\n\n_${flags.join(', ')}_`);
    }
    if (metadata.attachedWrapperClass) {
      markdown.appendMarkdown('\n\nWraps child with `' + metadata.attachedWrapperClass + '`');
    }
    return markdown;
  }
}
