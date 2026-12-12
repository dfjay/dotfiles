/**
 * Formats edited files once at the end of a run, not after every edit: a file can be half-edited
 * between calls, and ktlint starts a JVM each time. Unformatted leftovers of an aborted run are
 * picked up by the next one.
 *
 * Formatters are linked by lib/post-edit-hook.nix to `<agent dir>/post-edit-format/<extension>`.
 */

import { existsSync, readFileSync, realpathSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { extname, isAbsolute, join, relative, resolve, sep } from "node:path";
import { getAgentDir, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

const FORMATTER_DIR = join(getAgentDir(), "post-edit-format");
const TIMEOUT_MS = 60_000;
// A failing formatter, such as nixfmt on a syntax error, is worth one retry, not an endless loop.
const MAX_CONTINUATIONS = 1;
const EDIT_TOOLS = new Set(["edit", "write"]);

function read(path: string): string | null {
	try {
		return readFileSync(path, "utf8");
	} catch {
		return null;
	}
}

function realPath(path: string): string {
	try {
		return realpathSync(path);
	} catch {
		return path;
	}
}

function isWithin(dir: string, file: string): boolean {
	const path = relative(dir, file);
	return path !== ".." && !path.startsWith(`..${sep}`) && !isAbsolute(path);
}

export default function postEditFormat(pi: ExtensionAPI) {
	const tempDir = tmpdir();
	const realTempDir = realPath(tempDir);
	const pending = new Set<string>();
	let continuations = 0;

	pi.on("input", (event) => {
		if (event.source !== "extension") continuations = 0;
	});

	pi.on("tool_result", (event, ctx) => {
		if (event.isError || !EDIT_TOOLS.has(event.toolName)) return;
		const path = event.input.path;
		if (typeof path !== "string") return;
		const file = path.replace(/^@/, "");
		pending.add(file.startsWith("~/") ? join(homedir(), file.slice(2)) : resolve(ctx.cwd, file));
	});

	pi.on("agent_before_settle", async (event, ctx) => {
		if (pending.size === 0) return;
		const { signal } = ctx;

		const reformatted: string[] = [];
		const failures: string[] = [];
		for (const file of pending) {
			if (signal?.aborted) break;
			try {
				const ext = extname(file).slice(1);
				if (!ext) continue;
				const formatter = join(FORMATTER_DIR, ext);
				if (!existsSync(formatter)) continue;
				// Check both spellings: macOS, for example, aliases /tmp to /private/tmp.
				if (isWithin(tempDir, file) || isWithin(realTempDir, realPath(file))) continue;
				const before = read(file);
				if (before === null) continue;
				const result = await pi.exec(formatter, [file], { cwd: ctx.cwd, timeout: TIMEOUT_MS, signal });
				if (signal?.aborted) break;
				if (result.code !== 0) {
					const output = `${result.stdout}${result.stderr}`.trim().split("\n").slice(0, 20).join("\n");
					failures.push(`${file}\n${output}`);
					continue;
				}
				if (read(file) !== before) reformatted.push(file);
			} finally {
				// Leave the interrupted file and the rest of the queue for the next run.
				if (!signal?.aborted) pending.delete(file);
			}
		}

		const entries = [...event.entries];
		if (reformatted.length > 0) {
			entries.push({
				type: "custom_message",
				customType: "post-edit-format",
				content: `Formatter rewrote these files after your edits. Read them again before editing:\n${reformatted.join("\n")}`,
				display: false,
			});
			ctx.ui.notify(`Formatted ${reformatted.length} file(s)`, "info");
		}
		if (failures.length === 0) {
			continuations = 0;
			return reformatted.length > 0 ? { entries } : undefined;
		}

		entries.push({
			type: "custom_message",
			customType: "post-edit-format-error",
			content: `The formatter failed on these files. Fix them:\n\n${failures.join("\n\n")}`,
			display: true,
		});
		if (signal?.aborted || continuations >= MAX_CONTINUATIONS) return { entries };
		continuations++;
		return { entries, continue: true };
	});
}
