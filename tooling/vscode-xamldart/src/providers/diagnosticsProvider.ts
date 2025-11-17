import * as vscode from 'vscode';
import { FX_ATTRIBUTES, FX_DIRECTIVES, FX_NAMESPACE_URI } from '../directives';
import { RegistryService } from '../registryService';
import { getNamespaceContext } from '../utils/namespaces';
import { scanStartTags } from '../utils/tagScanner';

export class XamlDiagnosticsProvider implements vscode.Disposable {
  private readonly diagnostics = vscode.languages.createDiagnosticCollection('xamlDart');
  private readonly disposables: vscode.Disposable[] = [];

  constructor(private readonly registry: RegistryService) {
    this.disposables.push(
      vscode.workspace.onDidOpenTextDocument((doc) => this.refresh(doc)),
      vscode.workspace.onDidCloseTextDocument((doc) => this.diagnostics.delete(doc.uri)),
      vscode.workspace.onDidChangeTextDocument((event) => this.refresh(event.document)),
      registry.onDidUpdate(() => this.refreshAll()),
    );
    this.refreshAll();
  }

  dispose() {
    this.diagnostics.dispose();
    for (const disposable of this.disposables) {
      disposable.dispose();
    }
  }

  private refreshAll() {
    for (const document of vscode.workspace.textDocuments) {
      this.refresh(document);
    }
  }

  private refresh(document: vscode.TextDocument) {
    if (!this.isXamlDocument(document)) {
      return;
    }
    const index = this.registry.getIndex();
    const namespaceContext = getNamespaceContext(document);
    const diagnostics: vscode.Diagnostic[] = [];
    for (const token of scanStartTags(document)) {
      const namespaceUri = token.prefix
        ? namespaceContext.prefixToUri.get(token.prefix)
        : namespaceContext.defaultNamespaceUri ?? index.defaultNamespace;
      if (!namespaceUri || namespaceUri === FX_NAMESPACE_URI) {
        continue;
      }
      const widget = index.lookup(token.name, namespaceUri);
      if (!widget) {
        diagnostics.push(
          new vscode.Diagnostic(
            token.nameRange,
            `Unknown tag "${token.name}" for namespace ${namespaceUri}.`,
            vscode.DiagnosticSeverity.Warning,
          ),
        );
        continue;
      }
      for (const attribute of token.attributes) {
        if (attribute.prefix && namespaceContext.prefixToUri.get(attribute.prefix) === FX_NAMESPACE_URI) {
          const knownDirectiveAttr = FX_ATTRIBUTES.find((entry) => entry.name === attribute.name);
          if (knownDirectiveAttr) {
            continue;
          }
          const directive = FX_DIRECTIVES.find((entry) => entry.name === token.name);
          const directiveAttr = directive?.attributes?.find((entry) => entry.name === attribute.name);
          if (directiveAttr) {
            continue;
          }
          continue; // Skip other prefixed attributes (custom namespaces).
        }
        if (attribute.prefix) {
          continue;
        }
        if (
          !widget.properties.has(attribute.name) &&
          !widget.attachedProperties.has(attribute.name)
        ) {
          diagnostics.push(
            new vscode.Diagnostic(
              attribute.range,
              `"${attribute.name}" is not a property of <${token.name}>.`,
              vscode.DiagnosticSeverity.Warning,
            ),
          );
        }
      }
    }
    this.diagnostics.set(document.uri, diagnostics);
  }

  private isXamlDocument(document: vscode.TextDocument): boolean {
    if (document.languageId === 'xml' || document.languageId === 'xaml') {
      return document.fileName.endsWith('.xaml');
    }
    return document.fileName.endsWith('.xaml');
  }
}
