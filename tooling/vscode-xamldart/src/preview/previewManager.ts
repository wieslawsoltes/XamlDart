import * as vscode from 'vscode';

import { Logger } from '../logger';
import { RegistryService } from '../registryService';
import { PreviewHostMessage, XamlPreviewPanel } from './previewPanel';
import type { PreviewUpdatePayload, PreviewViewModelPayload } from './types';

export class PreviewManager implements vscode.Disposable {
  private readonly panels = new Map<string, XamlPreviewPanel>();
  private readonly panelBindings = new Map<string, vscode.Uri>();
  private readonly disposables: vscode.Disposable[] = [];
  private cachedRegistrySources: PreviewUpdatePayload['registry'];
  private theme: 'light' | 'dark' | 'system';

  constructor(
    private readonly context: vscode.ExtensionContext,
    private readonly registry: RegistryService,
    private readonly logger: Logger,
  ) {
    this.theme = this.resolveTheme(vscode.window.activeColorTheme);
    this.disposables.push(
      vscode.window.onDidChangeActiveColorTheme((theme) => {
        this.theme = this.resolveTheme(theme);
        this.broadcastTheme();
      }),
      vscode.workspace.onDidChangeTextDocument((event) =>
        this.handleDocumentChange(event),
      ),
      vscode.workspace.onDidCloseTextDocument((document) =>
        this.handleDocumentClosed(document),
      ),
      registry.onDidUpdate(() => {
        this.cachedRegistrySources = undefined;
        this.broadcastRegistry();
      }),
    );
  }

  dispose() {
    for (const disposable of this.disposables) {
      disposable.dispose();
    }
    for (const panel of this.panels.values()) {
      panel.dispose();
    }
    this.panels.clear();
    this.panelBindings.clear();
  }

  async showPreview(target?: vscode.Uri): Promise<void> {
    const document = await this.resolveDocument(target);
    if (!document) {
      vscode.window.showWarningMessage('Open a .xaml file to preview.');
      return;
    }
    const panel = new XamlPreviewPanel(this.context, this.logger);
    panel.setTitle(`Preview: ${this.describeDocument(document.uri)}`);
    this.panels.set(panel.id, panel);
    this.panelBindings.set(panel.id, document.uri);
    panel.reveal();
    panel.onDidDispose(() => {
      this.panels.delete(panel.id);
      this.panelBindings.delete(panel.id);
    });
    panel.onDidMessage((message) => this.handlePanelMessage(panel, message));
    await this.sendBootstrap(panel);
    await this.pushDocumentUpdate(panel, document, { includeRegistry: false });
  }

  private async resolveDocument(uri?: vscode.Uri): Promise<vscode.TextDocument | undefined> {
    if (uri) {
      return vscode.workspace.openTextDocument(uri);
    }
    const editor = vscode.window.activeTextEditor;
    if (!editor || !this.isXamlDocument(editor.document)) {
      return undefined;
    }
    return editor.document;
  }

  private isXamlDocument(document: vscode.TextDocument): boolean {
    if (document.languageId === 'xaml') {
      return true;
    }
    return document.uri.fsPath.toLowerCase().endsWith('.xaml');
  }

  private describeDocument(uri: vscode.Uri): string {
    return vscode.workspace.asRelativePath(uri, false) || uri.fsPath;
  }

  private resolveTheme(theme: vscode.ColorTheme): 'light' | 'dark' | 'system' {
    switch (theme.kind) {
      case vscode.ColorThemeKind.Light:
        return 'light';
      case vscode.ColorThemeKind.Dark:
        return 'dark';
      default:
        return 'system';
    }
  }

  private async sendBootstrap(panel: XamlPreviewPanel) {
    const registry = await this.getRegistrySources();
    panel.postBootstrap({
      registry,
      theme: this.theme,
    });
  }

  private async pushDocumentUpdate(
    panel: XamlPreviewPanel,
    document: vscode.TextDocument,
    options: { includeRegistry: boolean },
  ) {
    const payload: PreviewUpdatePayload = {
      document: {
        text: document.getText(),
        path: document.uri.fsPath,
        uri: document.uri.toString(),
        displayName: this.describeDocument(document.uri),
      },
      theme: this.theme,
      viewModel: await this.loadPreviewData(document.uri),
    };
    if (options.includeRegistry) {
      payload.registry = await this.getRegistrySources();
    }
    panel.postUpdate(payload);
  }

  private async getRegistrySources(): Promise<PreviewUpdatePayload['registry']> {
    if (this.cachedRegistrySources) {
      return this.cachedRegistrySources;
    }
    const sources: PreviewUpdatePayload['registry'] = { sources: [] };
    for (const uri of this.registry.getActiveRegistryUris()) {
      try {
        const bytes = await vscode.workspace.fs.readFile(uri);
        sources.sources.push({
          uri: uri.toString(),
          contents: Buffer.from(bytes).toString('utf8'),
        });
      } catch (error) {
        this.logger.error(
          `Failed to read registry file: ${uri.fsPath}`,
          error as Error,
        );
      }
    }
    this.cachedRegistrySources = sources;
    return sources;
  }

  private async loadPreviewData(
    documentUri: vscode.Uri,
  ): Promise<PreviewViewModelPayload | undefined> {
    const candidates = await this.previewDataCandidates(documentUri);
    for (const candidate of candidates) {
      try {
        const contents = await vscode.workspace.fs.readFile(candidate);
        const decoded = Buffer.from(contents).toString('utf8').trim();
        if (!decoded) {
          continue;
        }
        return JSON.parse(decoded) as PreviewViewModelPayload;
      } catch (error) {
        this.logger.error(
          `Failed to parse preview data: ${candidate.fsPath}`,
          error as Error,
        );
      }
    }
    return undefined;
  }

  private async previewDataCandidates(uri: vscode.Uri): Promise<vscode.Uri[]> {
    const candidates: vscode.Uri[] = [];
    const withSuffix = vscode.Uri.file(`${uri.fsPath}.preview.json`);
    if (await this.fileExists(withSuffix)) {
      candidates.push(withSuffix);
    }
    const replaced = uri.fsPath.replace(/\.xaml$/i, '.preview.json');
    if (replaced !== uri.fsPath) {
      const candidate = vscode.Uri.file(replaced);
      if (await this.fileExists(candidate)) {
        candidates.push(candidate);
      }
    }
    return candidates;
  }

  private async fileExists(uri: vscode.Uri): Promise<boolean> {
    try {
      await vscode.workspace.fs.stat(uri);
      return true;
    } catch {
      return false;
    }
  }

  private handleDocumentChange(event: vscode.TextDocumentChangeEvent) {
    if (!this.isXamlDocument(event.document)) {
      return;
    }
    for (const [panelId, boundUri] of this.panelBindings) {
      if (boundUri.toString() !== event.document.uri.toString()) {
        continue;
      }
      const panel = this.panels.get(panelId);
      if (!panel) {
        continue;
      }
      void this.pushDocumentUpdate(panel, event.document, {
        includeRegistry: false,
      });
    }
  }

  private handleDocumentClosed(document: vscode.TextDocument) {
    for (const [panelId, boundUri] of this.panelBindings) {
      if (boundUri.toString() === document.uri.toString()) {
        this.panelBindings.delete(panelId);
      }
    }
  }

  private handlePanelMessage(
    panel: XamlPreviewPanel,
    message: PreviewHostMessage,
  ) {
    const payload =
        (typeof message.payload === 'object' && message.payload) ? (message.payload as Record<string, unknown>) : {};
    switch (message.kind) {
      case 'renderError': {
        const description =
            typeof payload.message === 'string'
              ? payload.message
              : 'Unknown error';
        this.logger.error(`Preview render error (${panel.id}): ${description}`);
        break;
      }
      case 'renderComplete': {
        const duration = payload.durationMs;
        if (typeof duration === 'number') {
          this.logger.debug(
            `Preview updated in ${duration.toFixed(0)}ms (${panel.id})`,
          );
        }
        break;
      }
      case 'log': {
        const content =
            typeof payload.message === 'string'
              ? payload.message
              : JSON.stringify(payload ?? {});
        this.logger.info(`Preview: ${content}`);
        break;
      }
      default:
        break;
    }
  }

  private async broadcastTheme() {
    for (const panel of this.panels.values()) {
      panel.postUpdate({
        theme: this.theme,
      });
    }
  }

  private async broadcastRegistry() {
    for (const [panelId, panel] of this.panels.entries()) {
      const boundUri = this.panelBindings.get(panelId);
      if (boundUri) {
        try {
          const document = await vscode.workspace.openTextDocument(boundUri);
          await this.pushDocumentUpdate(panel, document, { includeRegistry: true });
          continue;
        } catch (error) {
          this.logger.error(
            `Failed to reload document for preview: ${boundUri.fsPath}`,
            error as Error,
          );
        }
      }
      const registry = await this.getRegistrySources();
      panel.postUpdate({ registry });
    }
  }
}
