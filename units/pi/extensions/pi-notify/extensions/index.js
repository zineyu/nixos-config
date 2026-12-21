import { execFile } from "node:child_process";
import { accessSync, constants, readFileSync } from "node:fs";
import { delimiter, join } from "node:path";
import os from "node:os";

const DEFAULTS = {
  onComplete: true,
  onError: true,
  onQuestion: true,
  sound: true,
  volume: 0.4,
};

export function readSettingsKey(cwd, key, trusted = false) {
  const home = os.homedir();
  const dirs = [
    ...(trusted ? [join(cwd || process.cwd(), ".pi")] : []),
    process.env.PI_CODING_AGENT_DIR || join(home, ".pi", "agent"),
    join(home, ".pi", "agents"),
  ];
  for (const dir of dirs) {
    try {
      const parsed = JSON.parse(readFileSync(join(dir, "settings.json"), "utf8"));
      const v = parsed?.[key];
      if (v && typeof v === "object" && !Array.isArray(v)) return v;
      if (v !== undefined) {
        console.warn(
          `${key}: ${join(dir, "settings.json")} has a non-object "${key}" value — ignoring (trying next settings location)`,
        );
      }
    } catch {
    }
  }
  return undefined;
}

export function resolveConfig(user) {
  return { ...DEFAULTS, ...(user && typeof user === "object" ? user : {}) };
}

function hasBinary(name) {
  for (const dir of (process.env.PATH || "").split(delimiter)) {
    if (!dir) continue;
    try {
      accessSync(join(dir, name), constants.X_OK);
      return true;
    } catch {}
  }
  return false;
}

let backendCache;

export function detectBackend() {
  if (backendCache) return backendCache;
  if (process.platform === "darwin") {
    backendCache = hasBinary("osascript") ? "darwin" : "terminal";
  } else if (process.platform === "win32") {
    // WT_SESSION is deliberately NOT consulted: Windows Terminal sets it in
    // WSL too, where the platform is linux and must route through
    // notify-send/OSC — spawning powershell.exe there is wrong.
    backendCache = hasBinary("powershell.exe") ? "windows" : "terminal";
  } else {
    backendCache = hasBinary("notify-send") ? "linux" : "terminal";
  }
  return backendCache;
}

export function _resetBackendCacheForTest() {
  backendCache = undefined;
}

function run(cmd, args) {
  try {
    execFile(cmd, args, { timeout: 5000 }, (err) => {
      if (err) {}
    });
  } catch {}
}

export function sanitizeOsc(str) {
  return String(str).replace(/[\x00-\x1f\x7f]/g, "").replace(/;/g, ",");
}

export function appleScriptEscape(str) {
  return str.replace(/["\\]/g, "\\$&");
}

function notifyOSC777(title, body) {
  if (!process.stdout.isTTY) return;
  try {
    process.stdout.write(`\x1b]777;notify;${sanitizeOsc(title)};${sanitizeOsc(body)}\x07`);
  } catch {}
}

function notifyOSC99(title, body) {
  if (!process.stdout.isTTY) return;
  try {
    process.stdout.write(`\x1b]99;i=1:d=0;${sanitizeOsc(title)}\x1b\\`);
    process.stdout.write(`\x1b]99;i=1:p=body;${sanitizeOsc(body)}\x1b\\`);
  } catch {}
}

export function notify(title, body, backend = detectBackend()) {
  switch (backend) {
    case "darwin":
      run("osascript", ["-e", `display notification "${appleScriptEscape(body)}" with title "${appleScriptEscape(title)}"`]);
      return;
    case "windows":
      run("powershell.exe", ["-NoProfile", "-Command", toastScript(title, body)]);
      return;
    case "linux":
      run("notify-send", [title, body]);
      return;
    case "terminal":
      if (process.env.KITTY_WINDOW_ID) notifyOSC99(title, body);
      else notifyOSC777(title, body);
  }
}

export function toastScript(title, body) {
  const t = title.replace(/'/g, "''");
  const b = body.replace(/'/g, "''");
  return `[System.Reflection.Assembly]::LoadWithPartialName('System.Windows.Forms') > $null; $n = New-Object System.Windows.Forms.NotifyIcon; $n.Icon = [System.Drawing.SystemIcons]::Information; $n.Visible = $true; $n.ShowBalloonTip(5000, '${t}', '${b}', 'Info'); Start-Sleep -Seconds 6; $n.Dispose()`;
}

export function playSound(volume, backend = detectBackend()) {
  const v = Math.min(1, Math.max(0, Number(volume) || 0));
  switch (backend) {
    case "darwin":
      // afplay has no volume flag; rely on system volume. Default sound.
      run("afplay", ["/System/Library/Sounds/Glass.aiff"]);
      return;
    case "windows":
      run("powershell.exe", ["-NoProfile", "-Command", "[console]::beep(800, 300)"]);
      return;
    case "linux":
      run("paplay", ["--volume=" + Math.round(v * 65536), "/usr/share/sounds/freedesktop/stereo/complete.oga"].filter(Boolean));
      return;
    case "terminal":
      try { process.stdout.write("\x07"); } catch {}
  }
}

export default function notifyExtension(pi, opts = {}) {
  const doNotify = opts.notify || notify;
  const doSound = opts.playSound || playSound;

  pi.registerFlag("no-notify", {
    description: "Disable pi-notify desktop notifications and sounds",
    type: "boolean",
  });

  // CLI flags are immutable after parse; the runtime is active while the
  // factory runs, so capture once here instead of touching `pi` from event
  // handlers (which fire on a stale runner after session replacement/reload
  // and throw "extension ctx is stale").
  let noNotify = false;
  try {
    noNotify = Boolean(pi.getFlag("no-notify"));
  } catch {
    noNotify = false;
  }

  let cfg = resolveConfig(undefined);
  const refreshConfig = (cwd, trusted) => {
    try {
      cfg = resolveConfig(readSettingsKey(cwd, "notify", trusted));
    } catch {
      cfg = resolveConfig(undefined);
    }
  };

  const fire = (title, body, opts) => {
    try {
      if (noNotify) return;
      const kind = opts?.kind;
      if (kind === "complete" && !cfg.onComplete) return;
      if (kind === "error" && !cfg.onError) return;
      if (kind === "question" && !cfg.onQuestion) return;
      try { doNotify(title, body); } catch {}
      if (cfg.sound) {
        try { doSound(cfg.volume); } catch {}
      }
    } catch {
    }
  };

  let erroredThisTurn = false;

  pi.on("agent_settled", () => {
    if (erroredThisTurn) return;
    fire("Pi", "Task complete", { kind: "complete" });
  });
  pi.on("session_start", (_event, ctx) => {
    erroredThisTurn = false;
    refreshConfig(ctx?.cwd || process.cwd(), ctx?.isProjectTrusted?.() === true);
  });
  pi.on("turn_start", () => { erroredThisTurn = false; });
  pi.on("tool_result", (event) => {
    if (erroredThisTurn) return;
    if (event?.isError) {
      if (!noNotify && cfg.onError !== false) erroredThisTurn = true;
      fire("Pi", "An error occurred", { kind: "error" });
    }
  });

  pi.on("ui_prompt_start", (event) => {
    const title = typeof event?.title === "string" && event.title ? event.title : "waiting for your input";
    fire("Pi", `Question: ${title}`, { kind: "question" });
  });
}
