import * as vscode from 'vscode';
import { splitQualifiedName } from './completionContext';

export interface AttributeToken {
  name: string;
  prefix?: string;
  range: vscode.Range;
}

export interface TagToken {
  name: string;
  prefix?: string;
  range: vscode.Range;
  nameRange: vscode.Range;
  attributes: AttributeToken[];
}

export function scanStartTags(document: vscode.TextDocument): TagToken[] {
  const text = document.getText();
  const tokens: TagToken[] = [];
  const pattern = /<\s*(?!\/|!|\?)([A-Za-z_][\w.:-]*)([^<>]*)>/g;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(text))) {
    const fullMatch = match[0];
    const tagName = match[1];
    const tagStart = match.index;
    const tagEnd = tagStart + fullMatch.length;
    const nameIndex = text.indexOf(tagName, tagStart);
    if (nameIndex === -1) {
      continue;
    }
    const nameStart = nameIndex;
    const nameEnd = nameStart + tagName.length;
    const attributes = extractAttributes(fullMatch, tagName, tagStart, document);
    const [prefix, localName] = splitQualifiedName(tagName);
    tokens.push({
      name: localName,
      prefix,
      range: new vscode.Range(document.positionAt(tagStart), document.positionAt(tagEnd)),
      nameRange: new vscode.Range(document.positionAt(nameStart), document.positionAt(nameEnd)),
      attributes,
    });
  }
  return tokens;
}

function extractAttributes(
  fullTag: string,
  tagName: string,
  tagStart: number,
  document: vscode.TextDocument,
): AttributeToken[] {
  const attributes: AttributeToken[] = [];
  const nameIndex = fullTag.indexOf(tagName);
  if (nameIndex === -1) {
    return attributes;
  }
  let attrSlice = fullTag.substring(nameIndex + tagName.length);
  attrSlice = attrSlice.replace(/\s+$/, '');
  if (attrSlice.endsWith('/>')) {
    attrSlice = attrSlice.substring(0, attrSlice.length - 2);
  } else if (attrSlice.endsWith('>')) {
    attrSlice = attrSlice.substring(0, attrSlice.length - 1);
  }
  const leadingWhitespace = attrSlice.length - attrSlice.trimStart().length;
  attrSlice = attrSlice.trimStart();
  const attrPattern = /([A-Za-z_][\w.:-]*)\s*=/g;
  let match: RegExpExecArray | null;
  while ((match = attrPattern.exec(attrSlice))) {
    const rawName = match[1];
    const nameOffset = match.index;
    const absoluteStart =
      tagStart + nameIndex + tagName.length + leadingWhitespace + nameOffset;
    const absoluteEnd = absoluteStart + rawName.length;
    const [prefix, localName] = splitQualifiedName(rawName);
    attributes.push({
      name: localName,
      prefix,
      range: new vscode.Range(
        document.positionAt(absoluteStart),
        document.positionAt(absoluteEnd),
      ),
    });
  }
  return attributes;
}
