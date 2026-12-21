import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

import { debugError } from "./debug.ts";
import { openView } from "./logview.ts";
import type { KillReason, Task, TaskState } from "./registry.ts";
import { sanitize } from "./sanitize.ts";
import { watchGaps } from "./watch.ts";

export const MESSAGE_TYPE = "pi-bg-bash";
const TAIL_LINES = 20;
const TAIL_BYTES = 4096;
const READ_WINDOW = 64 * 1024;

export function formatRuntime(ms: number): string {
	const seconds = ms / 1000;
	if (seconds < 60) return `${seconds.toFixed(1)}s`;
	return `${Math.floor(seconds / 60)}m ${Math.floor(seconds % 60)}s`;
}

function fromCharacterBoundary(buffer: Buffer): Buffer {
	let start = 0;
	while (start < buffer.length && start < 3 && (buffer[start] & 0xc0) === 0x80) start++;
	return buffer.subarray(start);
}

export function logTail(task: Task, maxLines = TAIL_LINES, maxBytes = TAIL_BYTES): { text: string; cut: boolean } {
	let buffer: Buffer;
	let size: number;
	try {
		const view = openView(task);
		try {
			size = view.size;
			buffer = view.read(Math.max(0, size - READ_WINDOW), size);
		} finally {
			view.close();
		}
	} catch (error) {
		debugError("log-tail", error, { task: task.id, log: task.logPath });
		return { text: "(log unavailable)", cut: false };
	}
	const lines = sanitize(fromCharacterBoundary(buffer).toString("utf8")).replace(/\n$/, "").split("\n");
	const tail = lines.slice(-maxLines).join("\n");
	const bytes = Buffer.from(tail, "utf8");
	const cut = size > READ_WINDOW || lines.length > maxLines || bytes.length > maxBytes;
	if (bytes.length <= maxBytes) return { text: tail, cut };
	return { text: fromCharacterBoundary(bytes.subarray(bytes.length - maxBytes)).toString("utf8"), cut };
}

export function stateText(task: Task, markerCode?: number): string {
	if (task.state === "killed") return `killed (${task.reason})`;
	if (task.state === "exited") return `exited (code ${task.exitCode})`;
	if (task.state === "running") return markerCode === undefined ? "running" : `exited (code ${markerCode})`;
	return "exit unknown";
}

export type StateData = { state: TaskState; exit_code?: number; reason?: KillReason };
export type TaskData = StateData & {
	task_id: string;
	command: string;
	started_at_ms: number;
	ended_at_ms?: number;
	runtime_ms: number;
};

export function stateData(task: Task, markerCode?: number): StateData {
	if (task.state === "killed") return { state: "killed", reason: task.reason };
	if (task.state === "exited") return { state: "exited", exit_code: task.exitCode };
	if (task.state === "running" && markerCode !== undefined) return { state: "exited", exit_code: markerCode };
	return { state: task.state };
}

export function taskData(task: Task): TaskData {
	return {
		task_id: task.id,
		command: task.command,
		...stateData(task),
		started_at_ms: task.startedAt,
		...(task.endedAt === undefined ? {} : { ended_at_ms: task.endedAt }),
		runtime_ms: (task.endedAt ?? Date.now()) - task.startedAt,
	};
}

export function runtimeText(task: Task): string {
	return formatRuntime((task.endedAt ?? Date.now()) - task.startedAt);
}

export function taskLine(task: Task): string {
	return `${task.id} | ${stateText(task)} | ${runtimeText(task)} | ${oneLine(task.command)}`;
}

export function oneLine(command: string): string {
	const line = command.replace(/\s*\n\s*/g, " ⏎ ");
	return line.length > 200 ? `${line.slice(0, 200)}…` : line;
}

export function completionText(task: Task): string {
	const { text: tail, cut } = logTail(task);
	const label = cut
		? `Last output, cut to the last ${TAIL_LINES} lines or ${TAIL_BYTES / 1024} KiB; \`bash_output ${task.id}\` reads it all:`
		: "Last output:";
	return [
		`Background task ${task.id} finished: ${stateText(task)}, ran ${runtimeText(task)}.`,
		`Command: ${oneLine(task.command)}`,
		tail === "" ? "(no output)" : `${label}\n${tail}`,
		...(task.watch === undefined
			? []
			: [
					`Watch: ${task.watch.undelivered} event lines after seq ${task.watch.lastSentSeq} were not delivered; ${watchGaps(task.watch)}.${task.watch.finalReadFailed ? " Final scan unavailable." : ""} bash_output reads the log.`,
				]),
	].join("\n");
}

export function sendCompletion(pi: ExtensionAPI, task: Task): void {
	if (task.holdId !== undefined) task.completion ??= { content: completionText(task), sent: false };
	pi.sendMessage(
		{
			customType: MESSAGE_TYPE,
			content: task.completion?.content ?? completionText(task),
			display: true,
			details: { id: task.id, exitCode: task.exitCode, state: task.state, token: task.terminalToken },
		},
		{ deliverAs: "steer", triggerTurn: true },
	);
	if (task.completion !== undefined) task.completion.sent = true;
}
