import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

/** Absolute path to this extension directory. */
const EXT_DIR = dirname(fileURLToPath(import.meta.url));
const SKILLS_DIR = join(EXT_DIR, "pstack", "skills");

export default (pi: ExtensionAPI) => {
  // pstack 的技能随扩展一起发布（`pstack/skills/`），不在 pi 的默认扫描目录里，
  // 只能由扩展自己挂进技能目录。subagent 定义则由 home-manager 链接到
  // ~/.pi/agent/agents/，因为 subagents 扩展只从那里读全局 agent。
  pi.on("resources_discover", async () => ({ skillPaths: [SKILLS_DIR] }));
};
