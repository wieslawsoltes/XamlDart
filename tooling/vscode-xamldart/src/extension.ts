import * as vscode from 'vscode';
import { Logger } from './logger';
import { PackageResolver } from './packageResolver';
import { XamlCompletionProvider } from './providers/completionProvider';
import { XamlDefinitionProvider } from './providers/definitionProvider';
import { XamlDiagnosticsProvider } from './providers/diagnosticsProvider';
import { XamlHoverProvider } from './providers/hoverProvider';
import { XamlGeneratedNavigationProvider } from './providers/generatedNavigationProvider';
import { PreviewManager } from './preview/previewManager';
import { RegistryService } from './registryService';
import { getSettings } from './settings';

export async function activate(context: vscode.ExtensionContext) {
  const output = vscode.window.createOutputChannel('XamlDart');
  context.subscriptions.push(output);
  const initialSettings = getSettings();
  const logger = new Logger(output, initialSettings.loggingLevel);
  const packageResolver = new PackageResolver(logger);
  const registry = new RegistryService(context, logger, packageResolver);
  await registry.initialize(initialSettings);

  const selector: vscode.DocumentSelector = [
    { language: 'xml', scheme: 'file', pattern: '**/*.xaml' },
    { language: 'xaml', scheme: 'file' },
    { scheme: 'file', pattern: '**/*.xaml' },
  ];

  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider(
      selector,
      new XamlCompletionProvider(registry),
      '<',
      ' ',
      ':',
    ),
  );
  context.subscriptions.push(
    vscode.languages.registerHoverProvider(selector, new XamlHoverProvider(registry)),
  );

  const definitionProvider = new XamlDefinitionProvider(logger);
  definitionProvider.updateSettings(initialSettings);
  context.subscriptions.push(
    vscode.languages.registerDefinitionProvider(selector, definitionProvider),
  );

  const generatedSelector: vscode.DocumentSelector = [
    { language: 'dart', scheme: 'file', pattern: '**/*.xaml.dart' },
    { scheme: 'file', pattern: '**/*.xaml.dart' },
  ];
  const generatedNavigationProvider = new XamlGeneratedNavigationProvider(logger);
  context.subscriptions.push(
    vscode.languages.registerDefinitionProvider(generatedSelector, generatedNavigationProvider),
    vscode.languages.registerReferenceProvider(generatedSelector, generatedNavigationProvider),
  );

  const mapWatcher = vscode.workspace.createFileSystemWatcher('**/*.xaml.dart.map');
  const handleMapEvent = (uri: vscode.Uri) => {
    definitionProvider.invalidateSourceMap(uri);
    generatedNavigationProvider.invalidateSourceMap(uri);
  };
  context.subscriptions.push(
    mapWatcher,
    mapWatcher.onDidChange(handleMapEvent),
    mapWatcher.onDidCreate(handleMapEvent),
    mapWatcher.onDidDelete(handleMapEvent),
  );

  const dartWatcher = vscode.workspace.createFileSystemWatcher('**/*.xaml.dart');
  const handleDartEvent = (uri: vscode.Uri) => {
    const mapUri = vscode.Uri.file(`${uri.fsPath}.map`);
    definitionProvider.invalidateSourceMap(mapUri);
    generatedNavigationProvider.invalidateSourceMap(mapUri);
  };
  context.subscriptions.push(
    dartWatcher,
    dartWatcher.onDidChange(handleDartEvent),
    dartWatcher.onDidCreate(handleDartEvent),
    dartWatcher.onDidDelete(handleDartEvent),
  );

  const diagnostics = new XamlDiagnosticsProvider(registry);
  context.subscriptions.push(diagnostics);

  const previewManager = new PreviewManager(context, registry, logger);
  context.subscriptions.push(previewManager);

  const reloadCommand = vscode.commands.registerCommand('xamlDart.reloadRegistry', async () => {
    logger.info('Reloading widget registry...');
    await registry.reload();
    vscode.window.showInformationMessage('XamlDart registry reloaded.');
  });
  context.subscriptions.push(reloadCommand);
  context.subscriptions.push(
    vscode.commands.registerCommand('xamlDart.openPreview', async (uri?: vscode.Uri) => {
      await previewManager.showPreview(uri);
    }),
  );
  context.subscriptions.push(
    vscode.commands.registerCommand('xamlDart.refreshSourceMaps', () => {
      definitionProvider.refreshSourceMaps();
      generatedNavigationProvider.refreshSourceMaps();
      vscode.window.showInformationMessage('XamlDart source maps refreshed.');
    }),
  );

  context.subscriptions.push(
    vscode.workspace.onDidChangeConfiguration(async (event) => {
      if (!event.affectsConfiguration('xamlDart')) {
        return;
      }
      const updatedSettings = getSettings();
      logger.setLevel(updatedSettings.loggingLevel);
      definitionProvider.updateSettings(updatedSettings);
      await registry.reload(updatedSettings);
    }),
  );
}

export function deactivate() {
  // Handled via context subscriptions.
}
