import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const EXT_DIR = dirname(fileURLToPath(import.meta.url));
const SKILLS_DIR = join(EXT_DIR, "pstack", "skills");

export default (pi: ExtensionAPI) => {
  pi.on("resources_discover", async () => ({ skillPaths: [SKILLS_DIR] }));
};
