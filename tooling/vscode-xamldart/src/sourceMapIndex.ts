import * as vscode from 'vscode';

export interface RawSourceMapEntry {
  generatedLine?: number;
  generatedColumn?: number;
  generatedLength?: number;
  originalLine?: number;
  originalColumn?: number;
  originalLength?: number;
  source?: string;
  node?: string;
  dart?: string;
}

export interface RawSourceMapPayload {
  version?: number;
  source?: string;
  generated?: string;
  mappings?: RawSourceMapEntry[];
}

export interface SourceMapIndexEntry {
  xamlStart: number;
  xamlEnd: number;
  xamlRange: vscode.Range;
  generatedLine: number;
  generatedColumn: number;
  generatedLength: number;
  source?: string;
  node?: string;
  dart?: string;
}

/**
 * Indexes the entries inside a compiled .xaml.dart.map file to enable
 * fast lookups from a XAML offset to the generated Dart location.
 */
export class SourceMapIndex {
  private readonly entries: SourceMapIndexEntry[];
  private readonly generatedEntries: SourceMapIndexEntry[];

  private constructor(
    public readonly mapUri: vscode.Uri,
    entries: SourceMapIndexEntry[],
    public readonly sourceUri?: string,
    public readonly generatedUri?: string,
  ) {
    this.entries = entries.slice().sort((a, b) => a.xamlStart - b.xamlStart);
    this.generatedEntries = entries.slice().sort(compareGeneratedPosition);
  }

  static async fromUri(
    document: vscode.TextDocument,
    mapUri: vscode.Uri,
    payload?: RawSourceMapPayload,
  ): Promise<SourceMapIndex> {
    const effectivePayload = payload ?? (await readSourceMapPayload(mapUri));
    return SourceMapIndex.fromPayload(document, mapUri, effectivePayload);
  }

  static fromPayload(
    document: vscode.TextDocument,
    mapUri: vscode.Uri,
    payload: RawSourceMapPayload,
  ): SourceMapIndex {
    const mappings = Array.isArray(payload.mappings) ? payload.mappings : [];
    const entries: SourceMapIndexEntry[] = [];
    for (const mapping of mappings) {
      const entry = this.createEntry(document, mapping);
      if (entry) {
        entries.push(entry);
      }
    }
    return new SourceMapIndex(mapUri, entries, payload.source, payload.generated);
  }

  /**
   * Finds the mapping entry that contains the provided XAML offset.
   * Returns undefined if no entry covers the position.
   */
  findByOffset(offset: number): SourceMapIndexEntry | undefined {
    if (this.entries.length === 0 || Number.isNaN(offset)) {
      return undefined;
    }
    let left = 0;
    let right = this.entries.length - 1;
    while (left <= right) {
      const mid = Math.floor((left + right) / 2);
      const entry = this.entries[mid];
      const spanStart = entry.xamlStart;
      const spanEnd = Math.max(entry.xamlEnd, entry.xamlStart);
      const inclusiveEnd = spanEnd === spanStart ? spanStart : spanEnd - 1;
      if (offset < spanStart) {
        right = mid - 1;
        continue;
      }
      if (offset > inclusiveEnd) {
        left = mid + 1;
        continue;
      }
      return entry;
    }
    return undefined;
  }

  get size(): number {
    return this.entries.length;
  }

  /**
   * Finds the entry whose generated Dart location is closest to the supplied position.
   */
  findByGeneratedPosition(line: number, column: number): SourceMapIndexEntry | undefined {
    if (this.generatedEntries.length === 0) {
      return undefined;
    }
    const targetLine = line + 1;
    const targetColumn = column + 1;
    let best: SourceMapIndexEntry | undefined;
    let left = 0;
    let right = this.generatedEntries.length - 1;
    while (left <= right) {
      const mid = Math.floor((left + right) / 2);
      const entry = this.generatedEntries[mid];
      if (
        entry.generatedLine < targetLine ||
        (entry.generatedLine === targetLine && entry.generatedColumn <= targetColumn)
      ) {
        best = entry;
        left = mid + 1;
      } else {
        right = mid - 1;
      }
    }
    if (best) {
      return best;
    }
    // Cursor is before the first recorded entry; return earliest mapping.
    return this.generatedEntries[0];
  }

  private static createEntry(
    document: vscode.TextDocument,
    mapping: RawSourceMapEntry,
  ): SourceMapIndexEntry | undefined {
    const originalLine = toNumber(mapping.originalLine);
    const originalColumn = toNumber(mapping.originalColumn);
    if (originalLine === undefined || originalColumn === undefined) {
      return undefined;
    }
    const startOffset = this.toOffset(document, originalLine - 1, originalColumn - 1);
    if (startOffset === undefined) {
      return undefined;
    }
    const length = Math.max(0, toNumber(mapping.originalLength) ?? 0);
    const endOffset = startOffset + length;
    const startPosition = document.positionAt(startOffset);
    const endPosition = document.positionAt(endOffset);
    return {
      xamlStart: startOffset,
      xamlEnd: endOffset,
      xamlRange: new vscode.Range(startPosition, endPosition),
      generatedLine: toNumber(mapping.generatedLine) ?? 0,
      generatedColumn: toNumber(mapping.generatedColumn) ?? 0,
      generatedLength: Math.max(0, toNumber(mapping.generatedLength) ?? 0),
      source: mapping.source,
      node: mapping.node,
      dart: mapping.dart,
    };
  }

  private static toOffset(
    document: vscode.TextDocument,
    zeroBasedLine: number,
    zeroBasedColumn: number,
  ): number | undefined {
    if (zeroBasedLine < 0 || zeroBasedLine >= document.lineCount) {
      return undefined;
    }
    const line = document.lineAt(zeroBasedLine);
    const clampedColumn = clamp(zeroBasedColumn, 0, line.range.end.character);
    try {
      return document.offsetAt(new vscode.Position(zeroBasedLine, clampedColumn));
    } catch {
      return undefined;
    }
  }
}

function toNumber(value: unknown): number | undefined {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return value;
  }
  if (typeof value === 'string' && value.trim().length > 0) {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : undefined;
  }
  return undefined;
}

function clamp(value: number, min: number, max: number): number {
  if (Number.isNaN(value)) {
    return min;
  }
  return Math.min(Math.max(value, min), max);
}

export async function readSourceMapPayload(
  mapUri: vscode.Uri,
): Promise<RawSourceMapPayload> {
  const raw = await vscode.workspace.fs.readFile(mapUri);
  return JSON.parse(Buffer.from(raw).toString('utf8')) as RawSourceMapPayload;
}

function compareGeneratedPosition(a: SourceMapIndexEntry, b: SourceMapIndexEntry): number {
  if (a.generatedLine !== b.generatedLine) {
    return a.generatedLine - b.generatedLine;
  }
  return a.generatedColumn - b.generatedColumn;
}
