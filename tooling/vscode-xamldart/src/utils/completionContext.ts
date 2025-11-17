import * as vscode from 'vscode';

export type XamlCompletionContext =
  | {
      kind: 'tag';
      isClosing: boolean;
      partialTag: string;
    }
  | {
      kind: 'attribute';
      tagName: string;
      tagPrefix?: string;
      attributePrefix: string;
      existingAttributes: Set<string>;
    };

export function getCompletionContext(
  document: vscode.TextDocument,
  position: vscode.Position,
): XamlCompletionContext | undefined {
  const text = document.getText();
  const offset = document.offsetAt(position);
  const openIndex = text.lastIndexOf('<', offset);
  if (openIndex === -1) {
    return undefined;
  }
  const snippet = text.substring(openIndex, offset);
  if (snippet.includes('>')) {
    return undefined;
  }
  const afterBracket = snippet.substring(1);
  if (!afterBracket || afterBracket.startsWith('!') || afterBracket.startsWith('?')) {
    return undefined;
  }
  const isClosing = afterBracket.startsWith('/');
  const afterSlash = isClosing ? afterBracket.substring(1) : afterBracket;
  const trimmedStart = afterSlash.replace(/^[\s\r\n]+/, '');
  const nameMatch = /^([A-Za-z_][\w.:-]*)?/.exec(trimmedStart);
  const typedName = nameMatch?.[1] ?? '';
  const afterName = trimmedStart.substring(typedName.length);
  if (typedName.length === 0 || afterName.length === 0) {
    return {
      kind: 'tag',
      isClosing,
      partialTag: trimmedStart,
    };
  }
  const attributeFragment = afterName;
  if (isInsideAttributeValue(attributeFragment)) {
    return undefined;
  }
  const attributePrefix = extractAttributePrefix(attributeFragment);
  const existingAttributes = collectAttributeNames(text.substring(openIndex, offset));
  const [tagPrefix, localName] = splitQualifiedName(typedName);
  return {
    kind: 'attribute',
    tagName: localName,
    tagPrefix,
    attributePrefix,
    existingAttributes,
  };
}

function isInsideAttributeValue(fragment: string): boolean {
  let inSingle = false;
  let inDouble = false;
  for (const char of fragment) {
    if (char === '"' && !inSingle) {
      inDouble = !inDouble;
    } else if (char === '\'' && !inDouble) {
      inSingle = !inSingle;
    }
  }
  return inSingle || inDouble;
}

function extractAttributePrefix(fragment: string): string {
  const sanitized = fragment.replace(/"[^"]*"|'[^']*'/g, ' ');
  const match = /([A-Za-z_][\w.:-]*)$/.exec(sanitized);
  return match?.[1] ?? '';
}

function collectAttributeNames(fragment: string): Set<string> {
  const names = new Set<string>();
  const sanitized = fragment.replace(/"[^"]*"|'[^']*'/g, '""');
  const regex = /([A-Za-z_][\w.:-]*)\s*=\s*/g;
  let match: RegExpExecArray | null;
  while ((match = regex.exec(sanitized))) {
    names.add(match[1]);
  }
  return names;
}

export function splitQualifiedName(name: string): [string | undefined, string] {
  const colonIndex = name.indexOf(':');
  if (colonIndex === -1) {
    return [undefined, name];
  }
  return [name.substring(0, colonIndex), name.substring(colonIndex + 1)];
}
