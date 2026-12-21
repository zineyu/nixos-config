// The task registry, kept on `globalThis` because Pi loads extensions with
// `moduleCache: false`: module state does not survive `/reload`, this does.
// It holds the 2 s poller, the 250 ms log-limit check, and the current `pi` and
// context, which each load refreshes.
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

import { debug, debugError, exitFields, taskFields } from "./debug.ts";
import type { ForegroundRun } from "./foreground.ts";
import { removeHold } from "./holds.ts";
import { killGroup, killGroupNow } from "./kill.ts";
import type { LaunchOptions } from "./launch.ts";
import { appendLimitMarker, gzipLog, overLogLimit } from "./logs.ts";
import { locateMarker, type Marker } from "./logview.ts";
import { sendCompletion } from "./notify.ts";
import { processPort } from "./port.ts";
import type { Watch } from "./watch.ts";
import { finalizeOutput, type OutputState, outputPending, pumpOutput } from "./watch-events.ts";

const KEY = Symbol.for("pi-bg-bash.registry");
export const POLL_MS = 2000;
const LOG_LIMIT_MS = 250;
const READ_FAILURES_LIMIT = 5;

export type TaskState = "running" | "exited" | "exit-unknown" | "killed";

export type KillReason = "killed by agent" | "killed by user" | "timed out" | "log limit passed";

export type Task = {
	id: string;
	ownerSessionId: string;
	terminalToken: string;
	terminalObserved: boolean;
	terminalSeen?: boolean;
	completion?: { content: string; sent: boolean; rearm?: boolean };
	holdId?: string;
	killCallId?: string;
	watch?: Watch;
	command: string;
	cwd: string;
	logPath: string;
	pid: number;
	nonce: string;
	marker?: Marker;
	limitMarker?: { start: number; end: number };
	scanFrom: number;
	startedAt: number;
	endedAt?: number;
	state: TaskState;
	exitCode?: number;
	reason?: KillReason;
	deadline?: number;
	killing?: Promise<"killed" | "gone" | "stuck">;
	clearing?: Promise<Leftovers>;
	readPosition: number;
	notified: boolean;
	readFailures: number;
	toolCallId?: string;
};

type Registry = {
	tasks: Map<string, Task>;
	nextId: number;
	pi?: ExtensionAPI;
	ctx?: ExtensionContext;
	poller?: ReturnType<typeof setInterval>;
	limitTimer?: ReturnType<typeof setInterval>;
	groups: Set<number>;
	emptyGroups: Set<number>;
	launching: Set<Promise<void>>;
	foreground: Set<ForegroundRun>;
	output?: OutputState;
};

export type Leftovers = "none" | "stopped" | "stuck";

export function getRegistry(): Registry {
	const holder = globalThis as unknown as Record<symbol, Registry | undefined>;
	const registry = (holder[KEY] ??= {
		tasks: new Map(),
		nextId: 1,
		groups: new Set(),
		emptyGroups: new Set(),
		launching: new Set(),
		foreground: new Set(),
	});
	registry.groups ??= new Set();
	registry.emptyGroups ??= new Set();
	registry.launching ??= new Set();
	registry.foreground ??= new Set();
	return registry;
}

export async function launchGroup(options: LaunchOptions): Promise<number> {
	const registry = getRegistry();
	let open!: () => void;
	const gate = new Promise<void>((resolve) => (open = resolve));
	registry.launching.add(gate);
	try {
		const pid = await processPort().launch(options);
		registry.groups.add(pid);
		return pid;
	} finally {
		registry.launching.delete(gate);
		open();
	}
}

export function forgetGroup(pid: number): void {
	getRegistry().groups.delete(pid);
}

export async function endSession(): Promise<void> {
	const registry = getRegistry();
	stopTimers(registry);
	while (registry.launching.size > 0) await Promise.all([...registry.launching]);
	const tasks = [...registry.tasks.values()];
	for (const task of tasks) {
		task.notified = true;
		if (task.holdId !== undefined) {
			try {
				removeHold(task.ownerSessionId, task.holdId);
			} catch (error) {
				debugError("hold-cleanup", error, { task: task.id });
			}
		}
	}
	registry.output = undefined;
	const pids = new Set(
		[...registry.groups, ...tasks.map((task) => task.pid)].filter((pid) => !registry.emptyGroups.has(pid)),
	);
	registry.groups.clear();
	registry.emptyGroups.clear();
	registry.tasks.clear();
	updateFooter(registry);
	debug("session-end", { tasks: tasks.length, groups: [...pids] });
	const killed = await Promise.allSettled([...pids].map((pid) => killGroup(pid)));
	for (const result of killed) if (result.status === "rejected") debugError("session-end-kill", result.reason);
}

export function attach(pi: ExtensionAPI): void {
	const registry = getRegistry();
	registry.pi = pi;
	stopTimers(registry);
	startPollerIfNeeded(registry);
}

export function setContext(ctx: ExtensionContext): void {
	getRegistry().ctx = ctx;
}

export function ensurePoller(): void {
	startPollerIfNeeded(getRegistry());
}

export function runningCount(registry = getRegistry()): number {
	return [...registry.tasks.values()].filter((task) => task.state === "running").length;
}

export function updateFooter(registry: Registry = getRegistry()): void {
	try {
		const running = runningCount(registry);
		registry.ctx?.ui.setStatus("bg", running > 0 ? `bg: ${running}` : undefined);
	} catch (error) {
		debugError("footer", error);
	}
}

export { makeTask, type Reservation, release, reserve, startTask } from "./task.ts";

export function adopt(task: Task): Task {
	const registry = getRegistry();
	registry.tasks.set(task.id, task);
	debug("task-start", { ...taskFields(task), cwd: task.cwd, deadline: task.deadline });
	updateFooter(registry);
	startPollerIfNeeded(registry);
	return task;
}

function stopTimers(registry: Registry): void {
	if (registry.poller !== undefined) clearInterval(registry.poller);
	registry.poller = undefined;
	if (registry.limitTimer !== undefined) clearInterval(registry.limitTimer);
	registry.limitTimer = undefined;
}

function stopLimitTimer(registry: Registry): void {
	if (registry.limitTimer !== undefined) clearInterval(registry.limitTimer);
	registry.limitTimer = undefined;
}

function startPollerIfNeeded(registry: Registry): void {
	if (registry.poller === undefined && hasPending(registry)) {
		registry.poller = setInterval(() => poll(registry), POLL_MS);
		registry.poller.unref();
	}
	if (registry.limitTimer === undefined && runningCount(registry) > 0) {
		registry.limitTimer = setInterval(() => checkLogLimits(registry), LOG_LIMIT_MS);
		registry.limitTimer.unref();
	}
}

function checkLogLimits(registry: Registry): void {
	for (const task of registry.tasks.values()) {
		if (task.state !== "running" || task.killing !== undefined) continue;
		if (overLogLimit(task)) {
			killForLogLimit(registry, task).catch((error) => debugError("log-limit-kill", error, taskFields(task)));
		}
	}
	if (runningCount(registry) === 0) stopLimitTimer(registry);
}

function hasPending(registry: Registry): boolean {
	return outputPending() || [...registry.tasks.values()].some((task) => task.state === "running" || !task.notified);
}

function refresh(registry: Registry, task: Task): void {
	if (task.state !== "running") return;
	const alive = processPort().pidAlive(task.pid);
	let marker: Marker | undefined;
	let unreadable = false;
	try {
		marker = locateMarker(task);
		task.readFailures = 0;
	} catch (error) {
		debugError("locate-marker", error, { ...taskFields(task), alive, failures: task.readFailures + 1 });
		if ((error as NodeJS.ErrnoException).code !== "ENOENT") {
			task.readFailures++;
			if (alive || task.readFailures < READ_FAILURES_LIMIT) return;
		}
		unreadable = true;
	}
	if (marker === undefined && alive && !unreadable) return;
	task.endedAt = Date.now();
	task.state = marker === undefined ? "exit-unknown" : "exited";
	task.exitCode = marker?.code;
	if (marker !== undefined && !processPort().groupAlive(task.pid)) registry.emptyGroups.add(task.pid);
	updateFooter(registry);
	debug("task-exit", { ...exitFields(task), by: "poller" });
}

function pollTask(registry: Registry, task: Task): void {
	if (task.killing !== undefined) return;
	refresh(registry, task);
	if (task.state === "running") {
		if (overLogLimit(task)) {
			killForLogLimit(registry, task).catch((error) => debugError("log-limit-kill", error, taskFields(task)));
			return;
		}
		if (task.deadline !== undefined && Date.now() >= task.deadline) {
			debug("deadline", { ...taskFields(task), deadline: task.deadline });
			killTask(task, "timed out", { notify: true }).catch((error) =>
				debugError("deadline-kill", error, taskFields(task)),
			);
		}
		return;
	}
	notifyOnce(registry, task);
}

export async function killTask(
	task: Task,
	reason: KillReason,
	options: { notify: boolean },
): Promise<"finished" | "gone" | "killed" | "stuck" | "cleared" | "leftover-stuck"> {
	const registry = getRegistry();
	debug("kill-request", { ...taskFields(task), reason, notify: options.notify, joined: task.killing !== undefined });
	if (task.killing === undefined) {
		refresh(registry, task);
		if (task.state !== "running") {
			if (!options.notify) task.notified = true;
			task.clearing ??= stopLeftovers(task).finally(() => {
				task.clearing = undefined;
			});
			const left = await task.clearing;
			debug("kill", { ...exitFields(task), reason, leftovers: left });
			return left === "none" ? "finished" : left === "stopped" ? "cleared" : "leftover-stuck";
		}
		const stopping = stopGroup(registry, task, reason, options.notify);
		task.killing = stopping;
		const clear = () => {
			task.killing = undefined;
		};
		stopping.then(clear, clear);
	}
	if (!options.notify) task.notified = true;
	return task.killing;
}

async function stopLeftovers(task: Task): Promise<Leftovers> {
	if (getRegistry().emptyGroups.has(task.pid) || !processPort().groupAlive(task.pid)) return "none";
	// The wrapper writes the marker just before it exits, and Linux counts it until
	// Node reaps it, so the group may hold only the wrapper. Give it up to 200 ms to go.
	for (let i = 0; i < 20 && processPort().pidAlive(task.pid); i++) await new Promise((r) => setTimeout(r, 10));
	if (!processPort().groupAlive(task.pid)) return "none";
	const how = await killGroup(task.pid);
	return how === "gone" ? "none" : how === "stopped" ? "stopped" : "stuck";
}

async function stopGroup(
	registry: Registry,
	task: Task,
	reason: KillReason,
	notify: boolean,
): Promise<"killed" | "gone" | "stuck"> {
	const how = await killGroup(task.pid);
	task.endedAt = Date.now();
	if (how === "gone") {
		task.state = "exit-unknown";
	} else {
		task.state = "killed";
		task.reason = reason;
	}
	updateFooter(registry);
	debug("kill", { ...exitFields(task), reason, outcome: how });
	if (notify) {
		try {
			notifyOnce(registry, task);
		} catch (error) {
			debugError("notify", error, taskFields(task));
		}
	}
	return how === "stopped" ? "killed" : how;
}

async function killForLogLimit(registry: Registry, task: Task): Promise<"killed" | "gone" | "stuck"> {
	const stopping = (async () => {
		const how = await killGroupNow(task.pid);
		try {
			appendLimitMarker(task);
		} catch (error) {
			debugError("limit-marker", error, taskFields(task));
		}
		task.endedAt = Date.now();
		let marker: Marker | undefined;
		try {
			marker = locateMarker(task);
		} catch (error) {
			debugError("locate-marker", error, taskFields(task));
			marker = undefined;
		}
		if (marker !== undefined) {
			task.state = "exited";
			task.exitCode = marker.code;
		} else if (how === "gone") {
			task.state = "exit-unknown";
		} else {
			task.state = "killed";
			task.reason = "log limit passed";
		}
		if (how !== "stuck") registry.emptyGroups.add(task.pid);
		updateFooter(registry);
		debug("kill", { ...exitFields(task), reason: "log limit passed", outcome: how });
		try {
			notifyOnce(registry, task);
		} catch (error) {
			debugError("notify", error, taskFields(task));
		}
		return how === "gone" ? "gone" : how === "stuck" ? "stuck" : "killed";
	})();
	task.killing = stopping;
	const clear = () => {
		task.killing = undefined;
	};
	stopping.then(clear, clear);
	return stopping;
}

function poll(registry: Registry): void {
	for (const task of registry.tasks.values()) {
		try {
			pollTask(registry, task);
		} catch (error) {
			debugError("poll", error, taskFields(task));
		}
	}
	try {
		pumpOutput();
	} catch (error) {
		debugError("watch-delivery", error);
	}
	if (!hasPending(registry)) stopTimers(registry);
}

function notifyOnce(registry: Registry, task: Task): void {
	if (task.notified || registry.pi === undefined) return;
	task.notified = true;
	try {
		finalizeOutput(task);
		sendCompletion(registry.pi, task);
	} catch (error) {
		task.notified = false;
		throw error;
	}
	if (!processPort().groupAlive(task.pid))
		void gzipLog(task).catch((error) => debugError("gzip", error, taskFields(task)));
}
