import { convertToLlm } from "@earendil-works/pi-coding-agent";

export const toLlmSafe = (message: unknown): any[] => {
  try {
    return convertToLlm([message as any]);
  } catch {
    return [];
  }
};

export const isSkippedCustom = (m: any, skipCustomTypes: readonly string[]): boolean =>
  m?.role === "custom" && skipCustomTypes.includes(m?.customType);

export const toLiveMessage = (entry: any): { role: string; content: unknown; [key: string]: unknown } | null => {
  if (entry.type === "message" && entry.message) return entry.message;
  if (entry.type === "custom_message") {
    return {
      role: "custom",
      customType: entry.customType,
      content: entry.content,
      display: entry.display,
      details: entry.details,
      timestamp: entry.timestamp != null ? new Date(entry.timestamp).getTime() : undefined,
    };
  }
  if (entry.type === "branch_summary") {
    return {
      role: "branchSummary",
      summary: entry.summary,
      fromId: entry.fromId,
      content: undefined,
      timestamp: entry.timestamp != null ? new Date(entry.timestamp).getTime() : undefined,
    };
  }
  return null;
};

export const toSummaryMessage = (message: any) => {
  const [converted] = toLlmSafe(message);
  if (!converted) return undefined;
  if (message.role === "bashExecution") return message;
  if (message.role === "custom" || message.role === "branchSummary" || message.role === "compactionSummary") {
    return { ...converted, injected: true };
  }
  return converted;
};
