export interface PreviewRegistrySource {
  readonly uri?: string;
  readonly contents: string;
}

export interface PreviewViewModelPayload {
  readonly values?: Record<string, unknown>;
  readonly listenableValues?: Record<string, unknown>;
  readonly commands?: Record<string, unknown>;
}

export interface PreviewDocumentPayload {
  readonly text: string;
  readonly path?: string;
  readonly uri?: string;
  readonly displayName?: string;
}

export interface PreviewUpdatePayload {
  document?: PreviewDocumentPayload;
  registry?: {
    sources: PreviewRegistrySource[];
  };
  viewModel?: PreviewViewModelPayload;
  diagnostics?: ReadonlyArray<Record<string, unknown>>;
  theme?: 'light' | 'dark' | 'system';
}
