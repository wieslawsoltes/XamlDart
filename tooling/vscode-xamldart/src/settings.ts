import * as vscode from 'vscode';
import type { LogLevel } from './logger';

export interface XamlDartSettings {
  registryPaths: string[];
  generatedSearchPaths: string[];
  loggingLevel: LogLevel;
}

export function getSettings(): XamlDartSettings {
  const config = vscode.workspace.getConfiguration('xamlDart');
  const registryPaths = config.get<string[]>('registry.paths') ?? [];
  const generatedSearchPaths = config.get<string[]>('generated.searchPaths') ?? [];
  const loggingLevel = (config.get<LogLevel>('logging.level') ?? 'info');
  return {
    registryPaths,
    generatedSearchPaths,
    loggingLevel,
  };
}
