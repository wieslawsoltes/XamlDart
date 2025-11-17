import * as path from 'path';
import * as vscode from 'vscode';
import { Logger } from './logger';
import { PackageResolver } from './packageResolver';
import type { XamlDartSettings } from './settings';

interface RawRegistryFile {
  namespaces?: RawNamespace[];
  widgets?: RawWidget[];
}

interface RawNamespace {
  prefix?: string;
  uri?: string;
  package?: string;
}

interface RawWidget {
  tag?: string;
  class?: string;
  import?: string;
  constFriendly?: boolean;
  canAcceptChildren?: boolean;
  namespace?: string;
  properties?: Record<string, RawProperty | undefined>;
  attachedProperties?: Record<string, RawProperty | undefined>;
}

interface RawProperty {
  name?: string;
  type?: string;
  required?: boolean;
  isList?: boolean;
  isChildProperty?: boolean;
  supportsBinding?: boolean;
  supportsExpression?: boolean;
  attachedWrapperClass?: string;
  attachedChildParameter?: string;
  attachedValueParameter?: string;
}

export interface PropertyMetadata {
  name: string;
  type: string;
  required: boolean;
  isList: boolean;
  isChildProperty: boolean;
  supportsBinding: boolean;
  supportsExpression: boolean;
  attachedWrapperClass?: string;
  attachedChildParameter?: string;
  attachedValueParameter?: string;
}

export interface WidgetEntry {
  tag: string;
  namespaceUri: string;
  dartClass: string;
  importUri: string;
  constFriendly: boolean;
  canAcceptChildren: boolean;
  properties: Map<string, PropertyMetadata>;
  attachedProperties: Map<string, PropertyMetadata>;
}

export interface RegistryNamespace {
  prefix: string;
  uri: string;
  importUri?: string;
}

interface ParsedRegistry {
  entries: WidgetEntry[];
  namespaces: RegistryNamespace[];
  defaultNamespaceUri?: string;
}

function buildPropertyMap(source: Record<string, RawProperty | undefined> | undefined): Map<string, PropertyMetadata> {
  const map = new Map<string, PropertyMetadata>();
  if (!source) {
    return map;
  }
  for (const [name, metadata] of Object.entries(source)) {
    if (!metadata) {
      continue;
    }
    map.set(name, {
      name: metadata.name ?? name,
      type: metadata.type ?? 'dynamic',
      required: metadata.required ?? false,
      isList: metadata.isList ?? false,
      isChildProperty: metadata.isChildProperty ?? false,
      supportsBinding: metadata.supportsBinding ?? true,
      supportsExpression: metadata.supportsExpression ?? true,
      attachedWrapperClass: metadata.attachedWrapperClass,
      attachedChildParameter: metadata.attachedChildParameter,
      attachedValueParameter: metadata.attachedValueParameter,
    });
  }
  return map;
}

function parseRegistryFile(contents: string): ParsedRegistry {
  const decoded = JSON.parse(contents) as RawRegistryFile;
  const namespaceNodes = Array.isArray(decoded.namespaces) ? decoded.namespaces : [];
  const namespaces: RegistryNamespace[] = [];
  for (const raw of namespaceNodes) {
    if (!raw) {
      continue;
    }
    const prefix = (raw.prefix ?? '').trim();
    const uri = (raw.uri ?? '').trim();
    if (!uri) {
      continue;
    }
    namespaces.push({
      prefix,
      uri,
      importUri: (raw.package ?? '').trim() || undefined,
    });
  }
  const defaultNamespace = namespaces.find((ns) => ns.prefix === '') ?? namespaces[0];
  const defaultNamespaceUri = defaultNamespace?.uri;
  const widgets = Array.isArray(decoded.widgets) ? decoded.widgets : [];
  const entries: WidgetEntry[] = [];
  for (const raw of widgets) {
    if (!raw || typeof raw.tag !== 'string') {
      continue;
    }
    const namespaceUri = resolveWidgetNamespace(
      typeof raw.namespace === 'string' ? raw.namespace : undefined,
      namespaces,
      defaultNamespaceUri,
    );
    entries.push({
      tag: raw.tag,
      namespaceUri: namespaceUri ?? '',
      dartClass: raw.class ?? raw.tag,
      importUri: raw.import ?? '',
      constFriendly: raw.constFriendly ?? false,
      canAcceptChildren: raw.canAcceptChildren ?? true,
      properties: buildPropertyMap(raw.properties as Record<string, PropertyMetadata | undefined> | undefined),
      attachedProperties: buildPropertyMap(
        raw.attachedProperties as Record<string, PropertyMetadata | undefined> | undefined,
      ),
    });
  }
  return {
    entries,
    namespaces,
    defaultNamespaceUri,
  };
}

function resolveWidgetNamespace(
  namespaceId: string | undefined,
  namespaces: RegistryNamespace[],
  fallback?: string,
): string | undefined {
  const trimmed = namespaceId?.trim();
  if (!trimmed) {
    return fallback;
  }
  const byUri = namespaces.find((ns) => ns.uri === trimmed);
  if (byUri) {
    return byUri.uri;
  }
  const byPrefix = namespaces.find((ns) => ns.prefix === trimmed);
  if (byPrefix) {
    return byPrefix.uri;
  }
  return trimmed;
}

export class WidgetRegistryIndex {
  private readonly entriesByNamespace = new Map<string, WidgetEntry[]>();
  private readonly entryLookup = new Map<string, WidgetEntry>();
  private readonly namespaces = new Map<string, RegistryNamespace>();

  constructor(
    private readonly entries: WidgetEntry[],
    namespaces: RegistryNamespace[],
    private readonly defaultNamespaceUri?: string,
  ) {
    for (const namespace of namespaces) {
      this.namespaces.set(namespace.uri, namespace);
    }
    for (const entry of entries) {
      const key = this.buildKey(entry.namespaceUri, entry.tag);
      this.entryLookup.set(key, entry);
      const bucket = this.entriesByNamespace.get(entry.namespaceUri) ?? [];
      bucket.push(entry);
      this.entriesByNamespace.set(entry.namespaceUri, bucket);
    }
  }

  static empty(): WidgetRegistryIndex {
    return new WidgetRegistryIndex([], [], undefined);
  }

  static fromParsed(registries: ParsedRegistry[]): WidgetRegistryIndex {
    const namespaces = new Map<string, RegistryNamespace>();
    const entries: WidgetEntry[] = [];
    let defaultNamespace: string | undefined;
    for (const registry of registries) {
      for (const ns of registry.namespaces) {
        if (!namespaces.has(ns.uri)) {
          namespaces.set(ns.uri, ns);
        }
        if (!defaultNamespace && ns.prefix === '') {
          defaultNamespace = ns.uri;
        }
      }
      entries.push(...registry.entries);
      if (!defaultNamespace && registry.defaultNamespaceUri) {
        defaultNamespace = registry.defaultNamespaceUri;
      }
    }
    return new WidgetRegistryIndex(entries, Array.from(namespaces.values()), defaultNamespace);
  }

  get defaultNamespace(): string | undefined {
    return this.defaultNamespaceUri;
  }

  getNamespaces(): RegistryNamespace[] {
    return Array.from(this.namespaces.values());
  }

  getEntries(): WidgetEntry[] {
    return this.entries;
  }

  listByNamespace(namespaceUri: string | undefined): WidgetEntry[] {
    const key = namespaceUri ?? this.defaultNamespaceUri ?? '';
    return this.entriesByNamespace.get(key) ?? [];
  }

  lookup(tagName: string, namespaceUri?: string): WidgetEntry | undefined {
    const targetNamespace = namespaceUri ?? this.defaultNamespaceUri ?? '';
    const key = this.buildKey(targetNamespace, tagName);
    return this.entryLookup.get(key);
  }

  private buildKey(namespaceUri: string, tag: string): string {
    return `${namespaceUri}::${tag}`;
  }
}

export class RegistryService implements vscode.Disposable {
  private readonly onDidUpdateEmitter = new vscode.EventEmitter<void>();
  readonly onDidUpdate = this.onDidUpdateEmitter.event;

  private index = WidgetRegistryIndex.empty();
  private watchers: vscode.FileSystemWatcher[] = [];
  private currentSettings: XamlDartSettings | undefined;
  private activeRegistryUris: vscode.Uri[] = [];

  constructor(
    private readonly context: vscode.ExtensionContext,
    private readonly logger: Logger,
    private readonly packageResolver: PackageResolver,
  ) {}

  dispose() {
    this.disposeWatchers();
    this.onDidUpdateEmitter.dispose();
  }

  getIndex(): WidgetRegistryIndex {
    return this.index;
  }

  async initialize(settings: XamlDartSettings): Promise<void> {
    await this.reload(settings);
  }

  async reload(settings?: XamlDartSettings): Promise<void> {
    if (settings) {
      this.currentSettings = settings;
    }
    const activeSettings = this.currentSettings;
    if (!activeSettings) {
      return;
    }
    const registryUris = await this.resolveRegistryUris(activeSettings.registryPaths);
    const registries: ParsedRegistry[] = [];
    for (const uri of registryUris) {
      try {
        const contents = await this.readFile(uri);
        registries.push(parseRegistryFile(contents));
      } catch (error) {
        this.logger.error(`Failed to load registry: ${uri.fsPath}`, error);
      }
    }
    if (registries.length === 0) {
      this.logger.error('No registry data could be loaded; keeping previous snapshot.');
      return;
    }
    this.index = WidgetRegistryIndex.fromParsed(registries);
    this.resetWatchers(registryUris);
    this.activeRegistryUris = registryUris;
    this.logger.info(`Loaded ${this.index.getEntries().length} registry entries.`);
    this.onDidUpdateEmitter.fire();
  }

  getActiveRegistryUris(): readonly vscode.Uri[] {
    return this.activeRegistryUris;
  }

  private async resolveRegistryUris(specs: string[]): Promise<vscode.Uri[]> {
    const uris: vscode.Uri[] = [];
    if (specs.length === 0) {
      uris.push(this.getFallbackRegistry());
      return uris;
    }
    const workspaceFolders = vscode.workspace.workspaceFolders ?? [];
    for (const spec of specs) {
      const trimmed = spec.trim();
      if (!trimmed) {
        continue;
      }
      let resolved: vscode.Uri | undefined;
      if (trimmed.startsWith('package:')) {
        resolved = await this.packageResolver.resolve(trimmed);
      } else if (path.isAbsolute(trimmed)) {
        resolved = vscode.Uri.file(trimmed);
      } else {
        for (const folder of workspaceFolders) {
          const candidatePath = path.resolve(folder.uri.fsPath, trimmed);
          const candidate = vscode.Uri.file(candidatePath);
          if (await this.exists(candidate)) {
            resolved = candidate;
            break;
          }
        }
      }
      if (resolved) {
        uris.push(resolved);
      } else {
        this.logger.error(`Unable to resolve registry path: ${trimmed}`);
      }
    }
    if (uris.length === 0) {
      uris.push(this.getFallbackRegistry());
    }
    return uris;
  }

  private getFallbackRegistry(): vscode.Uri {
    return vscode.Uri.file(this.context.asAbsolutePath('assets/default-registry.json'));
  }

  private async readFile(uri: vscode.Uri): Promise<string> {
    const bytes = await vscode.workspace.fs.readFile(uri);
    return Buffer.from(bytes).toString('utf8');
  }

  private async exists(uri: vscode.Uri): Promise<boolean> {
    try {
      await vscode.workspace.fs.stat(uri);
      return true;
    } catch {
      return false;
    }
  }

  private resetWatchers(registryUris: vscode.Uri[]) {
    this.disposeWatchers();
    for (const uri of registryUris) {
      const dir = path.dirname(uri.fsPath);
      const base = path.basename(uri.fsPath);
      const pattern = new vscode.RelativePattern(dir, base);
      const watcher = vscode.workspace.createFileSystemWatcher(pattern);
      const handleChange = () => {
        this.logger.debug(`Registry file changed: ${uri.fsPath}`);
        this.reload();
      };
      watcher.onDidChange(handleChange);
      watcher.onDidCreate(handleChange);
      watcher.onDidDelete(handleChange);
      this.watchers.push(watcher);
    }
  }

  private disposeWatchers() {
    for (const watcher of this.watchers) {
      watcher.dispose();
    }
    this.watchers = [];
  }
}
