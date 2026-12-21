import { spawn } from "node:child_process";
import {
	accessSync,
	chmodSync,
	closeSync,
	constants,
	mkdirSync,
	openSync,
	readFileSync,
	renameSync,
	rmSync,
	writeFileSync,
} from "node:fs";
import { homedir } from "node:os";
import { delimiter, join } from "node:path";

import * as pi from "@earendil-works/pi-coding-agent";

import { debugError } from "./debug.ts";

/**
 * The wrapper. `$1` is the command, `$2` the task's nonce, `$3` Pi's pid (unused
 * here; the watcher reads it), the rest the shell and its arguments. It runs the
 * command in that shell, then appends the marker line, which carries the nonce so
 * only this wrapper can write a valid one. The wrapper's own stderr is silenced,
 * so a job notice such as "Killed: 9" for a command that killed itself stays out of
 * the log; the command's stderr still goes to the log, through fd 3, which the
 * command does not inherit. The command runs in a subshell because dash prints
 * that notice while the command's own `2>&3` is still in effect.
 */
const WRAPPER = [
	"cmd=$1; nonce=$2; shift 3; exec 3>&2 2>/dev/null",
	'( "$@" "$cmd" 2>&3 3>&- ); code=$?',
	'printf "\\n__PI_BG_EXIT__:%s:%s\\n" "$nonce" "$code"',
].join("\n");

/**
 * The Pi-gone watcher: its own detached process outside the task's group (spec
 * Q34). `$1` is Pi's pid, `$2` the task's group, `$3` the nonce. It loops while
 * Pi lives, exiting when the group has no members left (`kill -s 0 -- -grp`;
 * EPERM/failure mean empty). When Pi is gone and the group still has members it
 * appends the GONE marker and SIGKILLs the group. `kill -s 0` works in dash and
 * bash 3.2; `kill -0 "$pi"` works in both too.
 */
const WATCH =
	'pi=$1; grp=$2; nonce=$3; exec 2>/dev/null; while kill -0 "$pi"; do kill -s 0 -- "-$grp" || exit 0; sleep 1; done; kill -s 0 -- "-$grp" || exit 0; printf "\\n__PI_BG_GONE__:%s\\n" "$nonce"; kill -s KILL -- "-$grp"';

export function stateRoot(): string {
	return join(process.env.XDG_STATE_HOME || join(homedir(), ".local", "state"), "pi-bg");
}

export const OWNER_FILE = "owner.pid";

export function sessionLogDir(sessionId: string): string {
	const dir = join(stateRoot(), sessionId);
	mkdirSync(dir, { recursive: true, mode: 0o700 });
	chmodSync(dir, 0o700);
	const tmp = join(dir, `${OWNER_FILE}.${process.pid}.tmp`);
	try {
		writeFileSync(tmp, String(process.pid), { mode: 0o600 });
		renameSync(tmp, join(dir, OWNER_FILE));
	} catch (error) {
		debugError("owner-marker", error, { dir });
		try {
			rmSync(tmp, { force: true });
		} catch (rmError) {
			debugError("owner-marker-rm", rmError, { dir });
		}
	}
	return dir;
}

export function ownerPid(dir: string): number | undefined {
	try {
		const pid = Number(readFileSync(join(dir, OWNER_FILE), "utf8").trim());
		return Number.isInteger(pid) && pid > 1 && pid <= 0x7fffffff ? pid : undefined;
	} catch (error) {
		if ((error as NodeJS.ErrnoException).code !== "ENOENT") debugError("owner-pid", error, { dir });
		return undefined;
	}
}

export type Shell = { shell: string; args: string[]; env: NodeJS.ProcessEnv };

export function resolveShell(): Shell {
	const api = pi as unknown as Record<string, ((...args: never[]) => unknown) | undefined>;
	let shell = "sh";
	let args = ["-c"];
	try {
		const config = api.getShellConfig?.() as { shell: string; args: string[] } | undefined;
		if (config !== undefined) ({ shell, args } = config);
	} catch (error) {
		debugError("shell-config", error);
	}
	let env: NodeJS.ProcessEnv | undefined;
	try {
		env = api.getShellEnv?.() as NodeJS.ProcessEnv | undefined;
	} catch (error) {
		debugError("shell-env", error);
	}
	if (env === undefined) {
		env = { ...process.env };
		try {
			const bin = join(api.getAgentDir?.() as string, "bin");
			const key = Object.keys(env).find((k) => k.toLowerCase() === "path") ?? "PATH";
			const current = env[key] ?? "";
			if (!current.split(delimiter).includes(bin)) env[key] = [bin, current].filter(Boolean).join(delimiter);
		} catch (error) {
			debugError("agent-dir", error);
		}
	}
	return { shell, args, env };
}

export type LaunchOptions = {
	command: string;
	cwd: string;
	logPath: string;
	nonce: string;
	shell?: Shell;
	piPid?: number;
	sessionEnv?: Record<string, string>;
};

export const SESSION_ENV_KEYS = ["PI_SESSION_ID", "PI_SESSION_FILE", "PI_PROVIDER", "PI_MODEL", "PI_REASONING_LEVEL"];

export async function launch(options: LaunchOptions): Promise<number> {
	const { command, cwd, logPath, nonce } = options;
	try {
		accessSync(cwd, constants.F_OK);
	} catch (error) {
		debugError("launch-cwd", error, { cwd });
		throw new Error(`Working directory does not exist: ${cwd}\nCannot execute bash commands.`);
	}
	const { shell, args, env: base } = options.shell ?? resolveShell();
	const env = { ...base };
	for (const key of SESSION_ENV_KEYS) delete env[key];
	Object.assign(env, options.sessionEnv);
	const fd = openSync(logPath, "wx", 0o600);
	try {
		const child = spawn(
			"sh",
			["-c", WRAPPER, "pi-bg", command, nonce, String(options.piPid ?? process.pid), shell, ...args],
			{
				cwd,
				env,
				detached: true,
				stdio: ["ignore", fd, fd],
			},
		);
		await new Promise<void>((resolve, reject) => {
			child.once("spawn", resolve);
			child.once("error", reject);
		});
		child.on("error", (error) => debugError("child-error", error, { pid: child.pid }));
		child.unref();
		if (child.pid === undefined) throw new Error(`could not start the shell for ${JSON.stringify(command)}`);
		try {
			const watcher = spawn(
				"sh",
				["-c", WATCH, "pi-bg-watch", String(options.piPid ?? process.pid), String(child.pid), nonce],
				{ detached: true, stdio: ["ignore", fd, fd] },
			);
			watcher.on("error", (error) => debugError("watcher-error", error, { pid: child.pid }));
			watcher.unref();
		} catch (error) {
			debugError("watcher-spawn", error, { pid: child.pid });
		}
		return child.pid;
	} catch (error) {
		rmSync(logPath, { force: true });
		throw error;
	} finally {
		closeSync(fd);
	}
}
