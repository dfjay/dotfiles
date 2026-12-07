import { spawn } from "node:child_process";
import { once } from "node:events";
import { readFileSync } from "node:fs";
import { isIP } from "node:net";
import { join } from "node:path";
import { domainToASCII } from "node:url";

const [name, sdkPath, profilePath, runtimeDir, shell, command] = process.argv.slice(2);
const { SandboxManager, SandboxRuntimeConfigSchema } = await import(sdkPath);
const config = SandboxRuntimeConfigSchema.parse(JSON.parse(readFileSync(profilePath, "utf8")));
// sops-nix paths start with %r, the runtime directory.
for (const key of ["denyRead", "denyWrite"]) {
  config.filesystem[key] = config.filesystem[key].map(path =>
    path.startsWith("%r/") ? join(runtimeDir, path.slice(3)) : path
  );
}

// SRT checks the resolved addresses when connecting to a DNS name.
function allowPublicWeb({ host, port }) {
  if ((port !== 80 && port !== 443) || host.includes(":")) return false;
  const name = domainToASCII(host).replace(/\.$/, "");
  return name !== "" && !isIP(name) && name !== "localhost" && !name.endsWith(".localhost");
}

let child;
const interrupted = new AbortController();
function interrupt(signal) {
  interrupted.abort();
  child?.kill(signal);
}
process.on("SIGINT", interrupt);
process.on("SIGTERM", interrupt);
process.on("SIGHUP", interrupt);

try {
  await SandboxManager.initialize(config, allowPublicWeb);
  const { argv, env } = await SandboxManager.wrapWithSandboxArgv(command, shell, undefined, interrupted.signal);
  interrupted.signal.throwIfAborted();
  child = spawn(argv[0], argv.slice(1), { env, stdio: "inherit" });
  const [code, signal] = await once(child, "exit");
  process.exitCode = code ?? (["SIGINT", "SIGTERM", "SIGHUP"].includes(signal) ? 0 : 1);
} catch (error) {
  if (!interrupted.signal.aborted) {
    console.error(`${name}: ${error.message}`);
    process.exitCode = 1;
  }
} finally {
  await SandboxManager.reset();
}
