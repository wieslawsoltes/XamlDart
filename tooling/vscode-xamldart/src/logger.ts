import * as vscode from 'vscode';

export type LogLevel = 'error' | 'info' | 'debug';

const levelOrder: Record<LogLevel, number> = {
  error: 0,
  info: 1,
  debug: 2,
};

export class Logger {
  private level: LogLevel;

  constructor(private readonly channel: vscode.OutputChannel, level: LogLevel) {
    this.level = level;
  }

  setLevel(level: LogLevel) {
    this.level = level;
  }

  error(message: string, error?: unknown) {
    if (!this.shouldLog('error')) {
      return;
    }
    const suffix = error instanceof Error ? `\n${error.stack ?? error.message}` : '';
    this.channel.appendLine(`[xamlDart][error] ${message}${suffix}`);
  }

  info(message: string) {
    if (!this.shouldLog('info')) {
      return;
    }
    this.channel.appendLine(`[xamlDart][info] ${message}`);
  }

  debug(message: string) {
    if (!this.shouldLog('debug')) {
      return;
    }
    this.channel.appendLine(`[xamlDart][debug] ${message}`);
  }

  private shouldLog(level: LogLevel) {
    return levelOrder[level] <= levelOrder[this.level];
  }
}
