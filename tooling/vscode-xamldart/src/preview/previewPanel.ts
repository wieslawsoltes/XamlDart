import * as crypto from 'crypto';
import * as vscode from 'vscode';

import { Logger } from '../logger';
import type { PreviewUpdatePayload } from './types';

export interface PreviewHostMessage {
  readonly kind: string;
  readonly panelId?: string;
  readonly payload?: unknown;
}

export class XamlPreviewPanel implements vscode.Disposable {
  readonly id: string;
  private readonly panel: vscode.WebviewPanel;
  private readonly disposables: vscode.Disposable[] = [];
  private readonly onDidDisposeEmitter = new vscode.EventEmitter<void>();
  private readonly onDidMessageEmitter =
      new vscode.EventEmitter<PreviewHostMessage>();

  constructor(
    private readonly context: vscode.ExtensionContext,
    private readonly logger: Logger,
  ) {
    this.id = crypto.randomUUID();
    this.panel = vscode.window.createWebviewPanel(
      'xamlDart.preview',
      'XamlDart Preview',
      {
        preserveFocus: true,
        viewColumn: vscode.ViewColumn.Beside,
      },
      {
        enableScripts: true,
        retainContextWhenHidden: true,
        localResourceRoots: [
          vscode.Uri.joinPath(this.context.extensionUri, 'media'),
        ],
      },
    );
    this.panel.webview.html = this.buildHtml(this.panel.webview);
    this.disposables.push(
      this.panel.onDidDispose(() => this.dispose()),
      this.panel.webview.onDidReceiveMessage((message: PreviewHostMessage) => {
        this.onDidMessageEmitter.fire(message);
      }),
    );
  }

  get onDidDispose(): vscode.Event<void> {
    return this.onDidDisposeEmitter.event;
  }

  get onDidMessage(): vscode.Event<PreviewHostMessage> {
    return this.onDidMessageEmitter.event;
  }

  reveal() {
    this.panel.reveal(undefined, true);
  }

  setTitle(title: string) {
    this.panel.title = title;
  }

  postBootstrap(payload: PreviewUpdatePayload) {
    this.postMessage('preview.bootstrap', payload);
  }

  postUpdate(payload: PreviewUpdatePayload) {
    this.postMessage('preview.update', payload);
  }

  private postMessage(command: string, payload: PreviewUpdatePayload) {
    this.panel.webview.postMessage({
      command,
      panelId: this.id,
      payload,
    });
  }

  private buildHtml(webview: vscode.Webview): string {
    const mediaRoot = vscode.Uri.joinPath(this.context.extensionUri, 'media');
    const scriptUri = webview.asWebviewUri(
      vscode.Uri.joinPath(mediaRoot, 'previewPanel.js'),
    );
    const frameUri = webview.asWebviewUri(
      vscode.Uri.joinPath(mediaRoot, 'preview', 'index.html'),
    );
    const nonce = this.generateNonce();
    const csp = [
      "default-src 'none';",
      `img-src ${webview.cspSource} https:;`,
      `script-src 'nonce-${nonce}';`,
      `style-src ${webview.cspSource} 'unsafe-inline';`,
      `frame-src ${webview.cspSource};`,
      `font-src ${webview.cspSource};`,
    ].join(' ');
    return `
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="UTF-8">
    <meta http-equiv="Content-Security-Policy" content="${csp}">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      body, html {
        padding: 0;
        margin: 0;
        height: 100%;
        background-color: var(--vscode-editor-background);
        color: var(--vscode-editor-foreground);
        font-family: var(--vscode-editor-font-family);
      }
      .preview-shell {
        display: flex;
        flex-direction: column;
        height: 100%;
      }
      iframe {
        flex: 1;
        border: 0;
        width: 100%;
        height: 100%;
      }
    </style>
    <script nonce="${nonce}">
      window.previewBootstrap = { panelId: '${this.id}' };
    </script>
  </head>
  <body>
    <div class="preview-shell">
      <iframe
        id="preview-frame"
        sandbox="allow-scripts allow-same-origin allow-pointer-lock"
        src="${frameUri}">
      </iframe>
    </div>
    <script nonce="${nonce}" src="${scriptUri}"></script>
  </body>
</html>
`.trim();
  }

  private generateNonce(): string {
    return crypto.randomBytes(16).toString('base64');
  }

  dispose() {
    this.onDidDisposeEmitter.fire();
    while (this.disposables.length) {
      const item = this.disposables.pop();
      item?.dispose();
    }
    this.onDidMessageEmitter.dispose();
    this.onDidDisposeEmitter.dispose();
  }
}
