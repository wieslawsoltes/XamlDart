import * as path from 'path';
import * as vscode from 'vscode';
import { Logger } from '../logger';
import {
  RawSourceMapPayload,
  readSourceMapPayload,
  SourceMapIndex,
} from '../sourceMapIndex';

export class XamlGeneratedNavigationProvider
implements vscode.DefinitionProvider, vscode.ReferenceProvider {
  private readonly mapCache = new Map<string, SourceMapIndex>();
  private readonly missingMapNotices = new Set<string>();
  private readonly missingSourceNotices = new Set<string>();
  private readonly missingEntryNotices = new Set<string>();

  constructor(private readonly logger: Logger) {}

  refreshSourceMaps() {
    this.logger.info('Clearing cached generated source map indices.');
    this.mapCache.clear();
    this.clearNotices();
  }

  invalidateSourceMap(uri: vscode.Uri) {
    const mapPath = uri.fsPath;
    let cleared = false;
    for (const key of this.mapCache.keys()) {
      if (key.startsWith(`${mapPath}:`)) {
        this.mapCache.delete(key);
        cleared = true;
      }
    }
    if (cleared) {
      this.logger.debug(`Invalidated reverse source map cache for ${mapPath}`);
    }
    this.clearNotices();
  }

  async provideDefinition(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): Promise<vscode.Definition | vscode.DefinitionLink[] | undefined> {
    const locations = await this.lookupLocations(document, position);
    if (!locations?.length) {
      return undefined;
    }
    return locations;
  }

  async provideReferences(
    document: vscode.TextDocument,
    position: vscode.Position,
    _context: vscode.ReferenceContext,
    _token: vscode.CancellationToken,
  ): Promise<vscode.Location[] | undefined> {
    const locations = await this.lookupLocations(document, position);
    if (!locations?.length) {
      return undefined;
    }
    return locations.map((link) => {
      const range = link.targetSelectionRange ?? link.targetRange;
      return new vscode.Location(link.targetUri, range);
    });
  }

  private async lookupLocations(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): Promise<vscode.DefinitionLink[] | undefined> {
    if (!document.uri.fsPath.endsWith('.xaml.dart')) {
      return undefined;
    }
    const artifacts = await this.loadArtifacts(document);
    if (!artifacts) {
      return undefined;
    }
    const entry = artifacts.index.findByGeneratedPosition(position.line, position.character);
    if (!entry) {
      this.notifyMissingEntry(document);
      this.logger.debug(
        `No source-map entry matched ${this.describeDocument(document)} `
        + `at line ${position.line + 1}, column ${position.character + 1}.`,
      );
      return undefined;
    }
    const originRange = this.resolveOriginRange(document, position);
    return [
      {
        originSelectionRange: originRange,
        targetUri: artifacts.xamlDocument.uri,
        targetRange: entry.xamlRange,
        targetSelectionRange: entry.xamlRange,
      },
    ];
  }

  private async loadArtifacts(
    document: vscode.TextDocument,
  ): Promise<{ index: SourceMapIndex; xamlDocument: vscode.TextDocument } | undefined> {
    const mapUri = vscode.Uri.file(`${document.uri.fsPath}.map`);
    if (!(await this.exists(mapUri))) {
      this.notifyMissingMap(document);
      return undefined;
    }
    const payload = await readSourceMapPayload(mapUri);
    const xamlDocument = await this.openSourceDocument(document, mapUri, payload);
    if (!xamlDocument) {
      return undefined;
    }
    const index = await this.loadIndex(mapUri, xamlDocument, payload);
    return { index, xamlDocument };
  }

  private async loadIndex(
    mapUri: vscode.Uri,
    document: vscode.TextDocument,
    payload: RawSourceMapPayload,
  ): Promise<SourceMapIndex> {
    const cacheKey = `${mapUri.fsPath}:${document.version}`;
    const cached = this.mapCache.get(cacheKey);
    if (cached) {
      return cached;
    }
    if (this.mapCache.size > 32) {
      this.mapCache.clear();
    }
    const index = SourceMapIndex.fromPayload(document, mapUri, payload);
    this.mapCache.set(cacheKey, index);
    return index;
  }

  private async openSourceDocument(
    generatedDocument: vscode.TextDocument,
    mapUri: vscode.Uri,
    payload: RawSourceMapPayload,
  ): Promise<vscode.TextDocument | undefined> {
    const inferred = this.inferXamlUri(generatedDocument.uri);
    if (inferred && await this.exists(inferred)) {
      return vscode.workspace.openTextDocument(inferred);
    }
    const fromPayload = await this.resolveSourceUriFromPayload(mapUri, payload);
    if (!fromPayload) {
      this.logger.error(
        `Unable to resolve XAML source for ${this.describeDocument(generatedDocument)}.`,
      );
      this.notifyMissingSource(generatedDocument);
      return undefined;
    }
    try {
      return await vscode.workspace.openTextDocument(fromPayload);
    } catch (error) {
      this.logger.error(`Failed to open ${fromPayload.fsPath}`, error);
      return undefined;
    }
  }

  private inferXamlUri(uri: vscode.Uri): vscode.Uri | undefined {
    const suffix = '.xaml.dart';
    if (!uri.fsPath.endsWith(suffix)) {
      return undefined;
    }
    const xamlPath = uri.fsPath.slice(0, uri.fsPath.length - '.dart'.length);
    return vscode.Uri.file(xamlPath);
  }

  private async resolveSourceUriFromPayload(
    mapUri: vscode.Uri,
    payload: RawSourceMapPayload,
  ): Promise<vscode.Uri | undefined> {
    const source = payload.source;
    if (!source || typeof source !== 'string' || !source.trim()) {
      return undefined;
    }
    const trimmed = source.trim();
    if (trimmed.startsWith('file://')) {
      const uri = vscode.Uri.parse(trimmed);
      if (await this.exists(uri)) {
        return uri;
      }
    }
    if (path.isAbsolute(trimmed)) {
      const uri = vscode.Uri.file(trimmed);
      if (await this.exists(uri)) {
        return uri;
      }
    }
    const relativeToMap = vscode.Uri.file(
      path.resolve(path.dirname(mapUri.fsPath), trimmed),
    );
    if (await this.exists(relativeToMap)) {
      return relativeToMap;
    }
    const folders = vscode.workspace.workspaceFolders ?? [];
    for (const folder of folders) {
      const candidate = vscode.Uri.file(path.resolve(folder.uri.fsPath, trimmed));
      if (await this.exists(candidate)) {
        return candidate;
      }
    }
    return undefined;
  }

  private async exists(uri: vscode.Uri): Promise<boolean> {
    try {
      await vscode.workspace.fs.stat(uri);
      return true;
    } catch {
      return false;
    }
  }

  private describeDocument(document: vscode.TextDocument): string {
    const folder = vscode.workspace.getWorkspaceFolder(document.uri);
    if (!folder) {
      return path.basename(document.uri.fsPath);
    }
    const relative = path.relative(folder.uri.fsPath, document.uri.fsPath);
    return relative || path.basename(document.uri.fsPath);
  }

  private resolveOriginRange(
    document: vscode.TextDocument,
    position: vscode.Position,
  ): vscode.Range {
    return document.getWordRangeAtPosition(position) ?? new vscode.Range(position, position);
  }

  private notifyMissingMap(document: vscode.TextDocument) {
    const key = this.describeDocument(document);
    this.notifyOnce(
      this.missingMapNotices,
      key,
      `No source map found for ${key}. Reverse navigation is unavailable.`,
    );
  }

  private notifyMissingSource(document: vscode.TextDocument) {
    const key = this.describeDocument(document);
    this.notifyOnce(
      this.missingSourceNotices,
      key,
      `Unable to resolve the originating XAML file for ${key}.`,
    );
  }

  private notifyMissingEntry(document: vscode.TextDocument) {
    const key = `${this.describeDocument(document)}:${document.version}`;
    this.notifyOnce(
      this.missingEntryNotices,
      key,
      `No mapping exists for the selected code in ${this.describeDocument(document)}. ` +
        'This may happen for synthetic widgets or directives.',
    );
  }

  private notifyOnce(set: Set<string>, key: string, message: string) {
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

  private clearNotices() {
    this.missingMapNotices.clear();
    this.missingSourceNotices.clear();
    this.missingEntryNotices.clear();
  }
}
