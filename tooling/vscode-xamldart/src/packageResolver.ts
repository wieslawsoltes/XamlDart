import * as vscode from 'vscode';
import { Logger } from './logger';

interface PackageConfigEntry {
  name: string;
  rootUri: string;
  packageUri?: string;
}

interface PackageConfig {
  packages: PackageConfigEntry[];
}

interface LoadedPackageConfig {
  baseUri: vscode.Uri;
  data: PackageConfig;
}

export class PackageResolver {
  private readonly cache = new Map<string, LoadedPackageConfig | null>();

  constructor(private readonly logger: Logger) {}

  async resolve(spec: string): Promise<vscode.Uri | undefined> {
    const trimmed = spec.trim();
    if (!trimmed.startsWith('package:')) {
      return undefined;
    }
    const workspaceFolders = vscode.workspace.workspaceFolders;
    if (!workspaceFolders || workspaceFolders.length === 0) {
      return undefined;
    }
    const remainder = trimmed.substring('package:'.length);
    const slashIndex = remainder.indexOf('/');
    const packageName = slashIndex === -1 ? remainder : remainder.substring(0, slashIndex);
    const relativePath = slashIndex === -1 ? '' : remainder.substring(slashIndex + 1);

    for (const folder of workspaceFolders) {
      const config = await this.loadConfig(folder);
      if (!config) {
        continue;
      }
      const entry = config.data.packages.find((pkg) => pkg.name === packageName);
      if (!entry) {
        continue;
      }
      const resolved = await this.resolveEntry(entry, relativePath, config.baseUri);
      if (resolved) {
        return resolved;
      }
    }
    this.logger.debug(`Failed to resolve ${spec} using workspace package configs.`);
    return undefined;
  }

  private async loadConfig(folder: vscode.WorkspaceFolder): Promise<LoadedPackageConfig | null> {
    const key = folder.uri.toString();
    if (this.cache.has(key)) {
      return this.cache.get(key) ?? null;
    }
    const candidate = vscode.Uri.joinPath(folder.uri, '.dart_tool', 'package_config.json');
    try {
      const bytes = await vscode.workspace.fs.readFile(candidate);
      const text = Buffer.from(bytes).toString('utf8');
      const data = JSON.parse(text) as PackageConfig;
      const baseUri = vscode.Uri.joinPath(folder.uri, '.dart_tool');
      const loaded: LoadedPackageConfig = { data, baseUri };
      this.cache.set(key, loaded);
      return loaded;
    } catch (error) {
      this.logger.debug(`No package_config.json for ${folder.name}: ${error}`);
      this.cache.set(key, null);
      return null;
    }
  }

  private async resolveEntry(
    entry: PackageConfigEntry,
    relative: string,
    baseUri: vscode.Uri,
  ): Promise<vscode.Uri | undefined> {
    const rootUri = this.resolveUri(entry.rootUri, baseUri);
    const packageUri = entry.packageUri ?? '';
    const libUri = packageUri ? this.resolveUri(packageUri, rootUri) : rootUri;
    const candidates: vscode.Uri[] = [];
    if (relative) {
      candidates.push(this.joinPath(libUri, relative));
      candidates.push(this.joinPath(rootUri, relative));
    } else {
      candidates.push(libUri);
      candidates.push(rootUri);
    }
    for (const candidate of candidates) {
      if (await this.exists(candidate)) {
        return candidate;
      }
    }
    return undefined;
  }

  private resolveUri(reference: string, base: vscode.Uri): vscode.Uri {
    try {
      const parsed = vscode.Uri.parse(reference);
      if (parsed.scheme.length > 0) {
        return parsed;
      }
    } catch {
      // Ignore parse errors and fall back to URL resolution.
    }
    const baseStr = base.toString();
    const normalizedBase = baseStr.endsWith('/') ? baseStr : `${baseStr}/`;
    const resolved = new URL(reference, normalizedBase);
    return vscode.Uri.parse(resolved.toString());
  }

  private joinPath(uri: vscode.Uri, fragment: string): vscode.Uri {
    const baseStr = uri.toString();
    const normalizedBase = baseStr.endsWith('/') ? baseStr : `${baseStr}/`;
    const resolved = new URL(fragment, normalizedBase);
    return vscode.Uri.parse(resolved.toString());
  }

  private async exists(uri: vscode.Uri): Promise<boolean> {
    try {
      await vscode.workspace.fs.stat(uri);
      return true;
    } catch {
      return false;
    }
  }
}
