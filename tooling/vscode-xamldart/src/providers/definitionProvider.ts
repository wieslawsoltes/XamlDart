import * as path from 'path';
import * as vscode from 'vscode';
import { FX_NAMESPACE_URI } from '../directives';
import { Logger } from '../logger';
import { getSettings, XamlDartSettings } from '../settings';
import { SourceMapIndex, SourceMapIndexEntry } from '../sourceMapIndex';
import { getNamespaceContext, getPrefixesForUri } from '../utils/namespaces';
import { scanStartTags, TagToken } from '../utils/tagScanner';

export class XamlDefinitionProvider implements vscode.DefinitionProvider {
  private currentSettings: XamlDartSettings;
  private readonly mapCache = new Map<string, SourceMapIndex>();
  private readonly missingMapNotices = new Set<string>();
  private readonly staleEntryNotices = new Set<string>();

  constructor(private readonly logger: Logger) {
    this.currentSettings = getSettings();
  }

  updateSettings(settings: XamlDartSettings) {
    this.currentSettings = settings;
    this.clearSourceMapState();
  }

  refreshSourceMaps() {
    this.logger.info('Clearing cached source map indices.');
    this.clearSourceMapState();
  }

  invalidateSourceMap(uri: vscode.Uri) {
    const mapPath = uri.fsPath;
    let removed = false;
    for (const key of this.mapCache.keys()) {
      if (key.startsWith(`${mapPath}:`)) {
        this.mapCache.delete(key);
        removed = true;
      }
    }
    if (removed) {
      this.logger.debug(`Invalidated cached source map for ${mapPath}`);
    }
    this.missingMapNotices.clear();
    this.staleEntryNotices.clear();
  }

  async provideDefinition(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): Promise<vscode.Definition | vscode.DefinitionLink[] | undefined> {
    const tokens = scanStartTags(document);
    const withinTag = tokens.find((token) => token.range.contains(position));
    if (!withinTag) {
      return undefined;
    }
    if (!withinTag.nameRange.contains(position) &&
      !withinTag.attributes.some((attr) => attr.range.contains(position))) {
      return undefined;
    }
    const artifacts = await this.resolveGeneratedArtifacts(document);
    if (!artifacts) {
      return undefined;
    }
    const mappedLocation = await this.resolveViaSourceMap(
      document,
      position,
      artifacts,
      withinTag,
    );
    if (mappedLocation) {
      return [mappedLocation];
    }
    const symbol = this.resolveSymbolName(document);
    const location = await this.seekSymbol(artifacts.dartUri, symbol);
    return location ?? new vscode.Location(artifacts.dartUri, new vscode.Position(0, 0));
  }

  private clearSourceMapState() {
    this.mapCache.clear();
    this.missingMapNotices.clear();
    this.staleEntryNotices.clear();
  }

  private async resolveGeneratedArtifacts(
    document: vscode.TextDocument,
  ): Promise<GeneratedArtifacts | undefined> {
    const searchPaths = this.currentSettings.generatedSearchPaths ?? [];
    const workspaceFolder = vscode.workspace.getWorkspaceFolder(document.uri);
    const candidates: vscode.Uri[] = [];
    const filePath = document.uri.fsPath;
    const ext = path.extname(filePath);
    const withoutExt = filePath.slice(0, filePath.length - ext.length);
    if (!workspaceFolder) {
      candidates.push(vscode.Uri.file(`${withoutExt}.xaml.dart`));
    } else {
      const relative = path.relative(workspaceFolder.uri.fsPath, filePath);
      const relativeWithoutExt = relative.slice(0, relative.length - ext.length);
      const defaultCandidate = path.join(
        workspaceFolder.uri.fsPath,
        `${relativeWithoutExt}.xaml.dart`,
      );
      candidates.push(vscode.Uri.file(defaultCandidate));
      for (const searchPath of searchPaths) {
        const base = path.resolve(workspaceFolder.uri.fsPath, searchPath);
        const candidate = path.join(base, `${relativeWithoutExt}.xaml.dart`);
        candidates.push(vscode.Uri.file(candidate));
      }
    }
    const seen = new Set<string>();
    for (const candidate of candidates) {
      const key = candidate.fsPath;
      if (seen.has(key)) {
        continue;
      }
      seen.add(key);
      if (await this.exists(candidate)) {
        const sourceMapUri = await this.resolveSourceMapUri(candidate);
        return { dartUri: candidate, sourceMapUri };
      }
    }
    return undefined;
  }

  private async resolveViaSourceMap(
    document: vscode.TextDocument,
    position: vscode.Position,
    artifacts: GeneratedArtifacts,
    originToken?: TagToken,
  ): Promise<vscode.DefinitionLink | undefined> {
    if (!artifacts.sourceMapUri) {
      this.logMissingMap(document);
      return undefined;
    }
    const index = await this.loadSourceMapIndex(document, artifacts.sourceMapUri);
    if (!index) {
      this.logMissingMap(document);
      return undefined;
    }
    let offset: number;
    try {
      offset = document.offsetAt(position);
    } catch {
      return undefined;
    }
    const entry = index.findByOffset(offset);
    if (!entry) {
      this.logStaleEntry(document);
      return undefined;
    }
    if (entry.generatedLine <= 0 || entry.generatedColumn <= 0) {
      this.logStaleEntry(document);
      return undefined;
    }
    const originRange = this.resolveOriginRange(document, position, originToken);
    const generatedDocument = await vscode.workspace.openTextDocument(artifacts.dartUri);
    const targetRange = this.resolveGeneratedRange(generatedDocument, entry);
    return {
      originSelectionRange: originRange,
      targetUri: artifacts.dartUri,
      targetRange,
      targetSelectionRange: targetRange,
    };
  }

  private async loadSourceMapIndex(
    document: vscode.TextDocument,
    mapUri: vscode.Uri,
  ): Promise<SourceMapIndex | undefined> {
    const cacheKey = `${mapUri.fsPath}:${document.version}`;
    const cached = this.mapCache.get(cacheKey);
    if (cached) {
      return cached;
    }
    try {
      const index = await SourceMapIndex.fromUri(document, mapUri);
      if (this.mapCache.size > 16) {
        this.mapCache.clear();
      }
      this.mapCache.set(cacheKey, index);
      this.logger.debug(
        `Loaded ${index.size} source-map entries from ${mapUri.fsPath}`,
      );
      return index;
    } catch (error) {
      this.logger.error(
        `Failed to parse source map ${mapUri.fsPath}. Falling back to generated file.`,
        error,
      );
      return undefined;
    }
  }

  private async resolveSourceMapUri(candidate: vscode.Uri): Promise<vscode.Uri | undefined> {
    const mapUri = vscode.Uri.file(`${candidate.fsPath}.map`);
    if (await this.exists(mapUri)) {
      return mapUri;
    }
    return undefined;
  }

  private resolveSymbolName(document: vscode.TextDocument): string {
    const namespaceContext = getNamespaceContext(document);
    const prefixes = getPrefixesForUri(namespaceContext, FX_NAMESPACE_URI);
    const text = document.getText();
    for (const prefix of prefixes) {
      const regex = new RegExp(`${prefix}:Class\\s*=\\s*["']([^"']+)["']`);
      const match = regex.exec(text);
      if (match) {
        return normalizeClassName(match[1]);
      }
    }
    return widgetFunctionNameForPath(document.uri.fsPath);
  }

  private async seekSymbol(uri: vscode.Uri, symbol: string): Promise<vscode.Location | undefined> {
    try {
      const document = await vscode.workspace.openTextDocument(uri);
      const text = document.getText();
      const escaped = symbol.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const patterns = [
        new RegExp(`class\\s+${escaped}\\b`),
        new RegExp(`Widget\\s+${escaped}\\b`),
        new RegExp(`${escaped}\\s*\\(`),
      ];
      for (const pattern of patterns) {
        const match = pattern.exec(text);
        if (match) {
          const start = document.positionAt(match.index);
          const end = start.translate(0, symbol.length);
          return new vscode.Location(uri, new vscode.Range(start, end));
        }
      }
      return new vscode.Location(uri, new vscode.Position(0, 0));
    } catch {
      return undefined;
    }
  }

  private async exists(uri: vscode.Uri): Promise<boolean> {
    try {
      await vscode.workspace.fs.stat(uri);
      return true;
    } catch {
      return false;
    }
  }

  private logMissingMap(document: vscode.TextDocument) {
    const key = document.uri.toString();
    this.logOnce(
      this.missingMapNotices,
      key,
      `Source map unavailable for ${this.describeDocument(document)}. Falling back to generated file header.`,
    );
  }

  private logStaleEntry(document: vscode.TextDocument) {
    const key = `${document.uri.toString()}:${document.version}`;
    this.logOnce(
      this.staleEntryNotices,
      key,
      `Source map entry missing or stale for ${this.describeDocument(document)}. Falling back to generated file header.`,
    );
  }

  private describeDocument(document: vscode.TextDocument): string {
    const folder = vscode.workspace.getWorkspaceFolder(document.uri);
    if (!folder) {
      return path.basename(document.uri.fsPath);
    }
    const relative = path.relative(folder.uri.fsPath, document.uri.fsPath);
    return relative || path.basename(document.uri.fsPath);
  }

  private logOnce(set: Set<string>, key: string, message: string) {
    if (set.has(key)) {
      return;
    }
    if (set.size > 128) {
      set.clear();
    }
    set.add(key);
    this.logger.info(message);
    vscode.window.showInformationMessage(message);
  }

  private resolveOriginRange(
    document: vscode.TextDocument,
    position: vscode.Position,
    token?: TagToken,
  ): vscode.Range {
    if (token?.range) {
      return token.range;
    }
    return document.getWordRangeAtPosition(position) ?? new vscode.Range(position, position);
  }

  private resolveGeneratedRange(
    generatedDocument: vscode.TextDocument,
    entry: SourceMapIndexEntry,
  ): vscode.Range {
    const targetLine = Math.max(0, entry.generatedLine - 1);
    const targetColumn = Math.max(0, entry.generatedColumn - 1);
    const targetPosition = new vscode.Position(targetLine, targetColumn);
    const wordRange = generatedDocument.getWordRangeAtPosition(targetPosition);
    if (entry.generatedLength > 0) {
      const startOffset = generatedDocument.offsetAt(targetPosition);
      const text = generatedDocument.getText();
      const endOffset = Math.min(
        text.length,
        startOffset + entry.generatedLength,
      );
      if (endOffset > startOffset) {
        const endPosition = generatedDocument.positionAt(endOffset);
        return new vscode.Range(targetPosition, endPosition);
      }
    }
    return wordRange ?? new vscode.Range(targetPosition, targetPosition);
  }
}

function normalizeClassName(input: string): string {
  const parts = input.split(/[./\\]/).filter((part) => part.length > 0);
  const buffer: string[] = [];
  for (const part of parts) {
    const sanitized = part.replace(/[^a-zA-Z0-9_]/g, '');
    if (!sanitized) {
      continue;
    }
    buffer.push(sanitized[0].toUpperCase() + sanitized.slice(1));
  }
  let result = buffer.length ? buffer.join('') : 'GeneratedXamlWidget';
  if (!/^[A-Za-z_]/.test(result)) {
    result = `_${result}`;
  }
  return result;
}

function widgetFunctionNameForPath(filePath: string): string {
  const basename = path.basename(filePath, path.extname(filePath));
  const segments = basename.split('_').filter((segment) => segment.length > 0);
  const suffix = segments
    .map((segment) => segment[0].toUpperCase() + segment.slice(1))
    .join('');
  return `build${suffix || 'Widget'}`;
}

interface GeneratedArtifacts {
  dartUri: vscode.Uri;
  sourceMapUri?: vscode.Uri;
}
