/**
 * Ported from k0valik/pi-blackhole commit f82e07a (issue #28).
 */
import { forEachJsonlLine } from "./jsonl";
import type { ExtensionContext } from "@earendil-works/pi-coding-agent";

export const isCountedMessageEntry = (entry: any): boolean =>
  entry?.type === "message" && entry.message != null;

const createGlobalIndexBuilder = () => {
  const byId = new Map<string, number>();
  const ambiguous = new Set<string>();
  let messageIndex = 0;
  return {
    add(entry: any) {
      if (!isCountedMessageEntry(entry)) return;
      const id = entry?.id;
      if (typeof id === "string" && id.length > 0) {
        if (byId.has(id) || ambiguous.has(id)) {
          byId.delete(id);
          ambiguous.add(id);
        } else {
          byId.set(id, messageIndex);
        }
      }
      messageIndex++;
    },
    map: () => byId,
  };
};

export const buildGlobalIndexById = (entries: readonly any[]): Map<string, number> => {
  const b = createGlobalIndexBuilder();
  for (const entry of entries) b.add(entry);
  return b.map();
};

export const loadGlobalIndexById = (sessionFile: string): Map<string, number> | undefined => {
  const b = createGlobalIndexBuilder();
  let ok: boolean;
  try {
    ok = forEachJsonlLine(sessionFile, (line) => {
      if (line.length === 0) return;
      try {
        b.add(JSON.parse(line.toString("utf8")));
      } catch {
        // Corrupt lines are silently dropped by pi too.
      }
    });
  } catch {
    return undefined;
  }
  return ok ? b.map() : undefined;
};

export const getSessionGlobalIndexById = (
  sessionManager: ExtensionContext["sessionManager"] | undefined,
): Map<string, number> | undefined => {
  try {
    const entries = sessionManager?.getEntries?.();
    if (Array.isArray(entries)) return buildGlobalIndexById(entries);
  } catch {}
  try {
    const file = sessionManager?.getSessionFile?.();
    if (typeof file === "string" && file) return loadGlobalIndexById(file);
  } catch {}
};
