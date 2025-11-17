import * as vscode from 'vscode';

export interface NamespaceContext {
  prefixToUri: Map<string, string>;
  uriToPrefixes: Map<string, string[]>;
  defaultNamespaceUri?: string;
}

interface CachedNamespaceContext {
  version: number;
  context: NamespaceContext;
}

const namespaceCache = new WeakMap<vscode.TextDocument, CachedNamespaceContext>();

export function getNamespaceContext(document: vscode.TextDocument): NamespaceContext {
  const cached = namespaceCache.get(document);
  if (cached && cached.version === document.version) {
    return cached.context;
  }
  const context = extractNamespaceContext(document.getText());
  namespaceCache.set(document, { version: document.version, context });
  return context;
}

function extractNamespaceContext(text: string): NamespaceContext {
  const prefixToUri = new Map<string, string>();
  const uriToPrefixes = new Map<string, string[]>();
  const regex = /xmlns(?::([A-Za-z_][\w\-.]*))?\s*=\s*(["'])(.+?)\2/g;
  let match: RegExpExecArray | null;
  while ((match = regex.exec(text))) {
    const prefix = match[1] ?? '';
    const uri = match[3].trim();
    if (!uri) {
      continue;
    }
    prefixToUri.set(prefix, uri);
    const prefixes = uriToPrefixes.get(uri) ?? [];
    prefixes.push(prefix);
    uriToPrefixes.set(uri, prefixes);
  }
  const context: NamespaceContext = {
    prefixToUri,
    uriToPrefixes,
    defaultNamespaceUri: prefixToUri.get(''),
  };
  return context;
}

export function getPrefixesForUri(context: NamespaceContext, uri: string): string[] {
  return context.uriToPrefixes.get(uri) ?? [];
}
