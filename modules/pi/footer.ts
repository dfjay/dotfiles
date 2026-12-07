/**
 * Claude Code-style footer:
 *
 *   GPT-6.2 Sol(high)  dotfiles  ⎇ main*  12%  │  5h 40% ↻3h3m  7d 21% ↻4d9h  ⚡
 *
 * Subscription limits come from Codex responses (`x-codex-*` headers, `codex.rate_limits` events)
 * and are cached on disk. `/limits` shows the last snapshot.
 */

import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";

interface LimitWindow {
	label: string;
	percent: number;
	/** Unix seconds when the window resets. */
	resetAt: number | null;
	minutes: number | null;
}

const CACHE_FILE = path.join(
	process.env.PI_CODING_AGENT_DIR ?? path.join(os.homedir(), ".pi", "agent"),
	"cache",
	"footer-limits.json",
);

const num = (v: unknown): number | null => {
	const n = typeof v === "string" && v.trim() !== "" ? Number(v) : v;
	return typeof n === "number" && Number.isFinite(n) ? n : null;
};

function windowLabel(minutes: number | null, fallback: string): string {
	if (minutes == null || minutes <= 0) return fallback;
	const near = (target: number) => Math.abs(minutes - target) <= target * 0.05;
	if (near(300)) return "5h";
	if (near(10080)) return "7d";
	if (near(1440)) return "1d";
	if (near(43200)) return "30d";
	if (minutes % 1440 === 0) return `${minutes / 1440}d`;
	if (minutes % 60 === 0) return `${minutes / 60}h`;
	return `${minutes}m`;
}

function toWindow(raw: Record<string, unknown> | null | undefined, fallback: string): LimitWindow | null {
	if (!raw) return null;
	const percent = num(raw.used_percent ?? raw.usedPercent);
	if (percent == null) return null;
	const minutes = num(raw.window_minutes ?? raw.windowMinutes);
	let resetAt = num(raw.reset_at ?? raw.resetAt);
	if (resetAt == null) {
		const after = num(raw.reset_after_seconds ?? raw.resetAfterSeconds);
		if (after != null) resetAt = Math.floor(Date.now() / 1000) + after;
	}
	return { label: windowLabel(minutes, fallback), percent, resetAt, minutes };
}

function fromHeaders(headers: Record<string, string | string[] | undefined>): LimitWindow[] {
	const h: Record<string, string> = {};
	for (const [k, v] of Object.entries(headers ?? {})) {
		if (v != null) h[k.toLowerCase()] = Array.isArray(v) ? v[0] : v;
	}
	const out: LimitWindow[] = [];
	for (const [name, fallback] of [
		["primary", "5h"],
		["secondary", "7d"],
	] as const) {
		const w = toWindow(
			{
				used_percent: h[`x-codex-${name}-used-percent`],
				reset_at: h[`x-codex-${name}-reset-at`],
				window_minutes: h[`x-codex-${name}-window-minutes`],
				reset_after_seconds: h[`x-codex-${name}-reset-after-seconds`],
			},
			fallback,
		);
		if (w) out.push(w);
	}
	return out;
}

function fromStreamEvent(data: unknown): LimitWindow[] {
	const d = data as { type?: string; rate_limits?: Record<string, Record<string, unknown> | null> } | null;
	if (!d || d.type !== "codex.rate_limits" || !d.rate_limits) return [];
	const out: LimitWindow[] = [];
	const primary = toWindow(d.rate_limits.primary, "5h");
	const secondary = toWindow(d.rate_limits.secondary, "7d");
	if (primary) out.push(primary);
	if (secondary) out.push(secondary);
	return out;
}

/** Same shape as the Claude Code statusline: 3h3m, 4d9h, 12m. */
function countdown(resetAt: number | null): string {
	if (resetAt == null) return "";
	const s = Math.floor(resetAt - Date.now() / 1000);
	if (s <= 0) return "";
	if (s >= 86400) return `${Math.floor(s / 86400)}d${Math.floor((s % 86400) / 3600)}h`;
	if (s >= 3600) return `${Math.floor(s / 3600)}h${Math.floor((s % 3600) / 60)}m`;
	return `${Math.max(1, Math.floor(s / 60))}m`;
}

export default function claudeFooter(pi: ExtensionAPI) {
	let windows = new Map<string, LimitWindow>();
	let source = "none";
	let seenHeaders = 0;
	let seenStream = 0;
	let dirty = false;
	let gitBusy = false;
	let requestRender: (() => void) | undefined;

	const loadCache = () => {
		try {
			const saved = JSON.parse(fs.readFileSync(CACHE_FILE, "utf8")) as LimitWindow[];
			windows = new Map(saved.map((w) => [w.label, w]));
			source = "cache";
		} catch {
			// no cache yet
		}
	};

	const update = (found: LimitWindow[], from: string) => {
		if (found.length === 0) return;
		// A response replaces the snapshot; windows are not merged across responses.
		windows = new Map(found.map((w) => [w.label, w]));
		source = from;
		try {
			fs.mkdirSync(path.dirname(CACHE_FILE), { recursive: true });
			fs.writeFileSync(CACHE_FILE, JSON.stringify([...windows.values()]));
		} catch {
			// cache is best-effort
		}
		requestRender?.();
	};

	const refreshGit = async (ctx: ExtensionContext) => {
		if (gitBusy) return;
		gitBusy = true;
		try {
			const r = await pi.exec("git", ["diff", "--quiet", "--ignore-submodules", "HEAD"], {
				cwd: ctx.cwd,
				timeout: 5000,
			});
			const next = r.code === 1;
			if (next !== dirty) {
				dirty = next;
				requestRender?.();
			}
		} catch {
			// not a git repo
		} finally {
			gitBusy = false;
		}
	};

	pi.on("after_provider_response", (event) => {
		const found = fromHeaders(event.headers as Record<string, string>);
		if (found.length > 0) {
			seenHeaders++;
			update(found, "headers");
		}
	});

	pi.on("provider_stream_event", (event) => {
		const found = fromStreamEvent((event as { data?: unknown }).data);
		if (found.length > 0) {
			seenStream++;
			update(found, "websocket");
		}
	});

	pi.on("session_start", async (_event, ctx) => {
		loadCache();
		void refreshGit(ctx);
		if (ctx.mode !== "tui") return;

		ctx.ui.setFooter((tui, theme, footerData) => {
			requestRender = () => tui.requestRender();
			const unsubBranch = footerData.onBranchChange(() => {
				void refreshGit(ctx);
				tui.requestRender();
			});
			// Keep reset countdowns ticking.
			const timer = setInterval(() => tui.requestRender(), 30_000);

			const color = (pct: number) => (pct >= 80 ? "error" : pct >= 50 ? "warning" : "success");

			return {
				dispose() {
					unsubBranch();
					clearInterval(timer);
					requestRender = undefined;
				},
				invalidate() {},
				render(width: number): string[] {
					const parts: string[] = [];

					const thinking = pi.getThinkingLevel();
					const model = ctx.model?.name ?? ctx.model?.id ?? "no-model";
					parts.push(theme.bold(theme.fg("text", model)) + (thinking !== "off" ? theme.fg("muted", `(${thinking})`) : ""));
					parts.push(theme.fg("accent", path.basename(ctx.cwd) || ctx.cwd));

					const branch = footerData.getGitBranch();
					if (branch) parts.push(theme.fg("warning", `⎇ ${branch}${dirty ? "*" : ""}`));

					const usage = ctx.getContextUsage();
					parts.push(theme.fg("dim", usage?.percent == null ? "?%" : `${Math.floor(usage.percent)}%`));

					let line = parts.join("  ");

					const live = [...windows.values()]
						.filter((w) => w.resetAt == null || w.resetAt * 1000 > Date.now())
						.sort((a, b) => (a.minutes ?? 0) - (b.minutes ?? 0));
					if (live.length > 0) {
						line += `  ${theme.fg("dim", "│")}`;
						for (const w of live) {
							const pct = Math.floor(w.percent);
							const left = countdown(w.resetAt);
							line += `  ${theme.fg(color(pct), `${w.label} ${pct}%`)}`;
							if (left) line += ` ${theme.fg("dim", `↻${left}`)}`;
						}
					}

					const statuses = [...footerData.getExtensionStatuses().values()].filter(Boolean);
					if (statuses.length > 0) line += `  ${statuses.join(" ")}`;

					return [truncateToWidth(line, width)];
				},
			};
		});
	});

	for (const evt of ["tool_execution_end", "agent_end", "model_select"] as const) {
		pi.on(evt, async (_event, ctx) => {
			void refreshGit(ctx);
			requestRender?.();
		});
	}

	pi.registerCommand("limits", {
		description: "Show captured subscription limits (debug for the footer)",
		handler: async (_args, ctx) => {
			const lines = [...windows.values()].map(
				(w) => `${w.label}: ${w.percent}% resets in ${countdown(w.resetAt) || "?"} (window ${w.minutes ?? "?"}m)`,
			);
			ctx.ui.notify(
				[
					lines.length ? lines.join("\n") : "no limits captured yet",
					`source: ${source}; header responses: ${seenHeaders}; websocket events: ${seenStream}`,
					"Limits arrive only with the first Codex response of a session.",
				].join("\n"),
				"info",
			);
		},
	});
}
