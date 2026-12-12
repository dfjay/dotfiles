# dotfiles

NixOS and macOS configurations built with [flake-parts](https://github.com/hercules-ci/flake-parts),
[nix-darwin](https://github.com/nix-darwin/nix-darwin) and
[Home Manager](https://github.com/nix-community/home-manager).

## Hosts

| Host            | Platform         | Description        |
| --------------- | ---------------- | ------------------ |
| `dfjay-laptop`  | aarch64-darwin   | macOS (nix-darwin) |
| `dfjay-desktop` | x86_64-linux     | NixOS desktop      |
| `nl-vps`        | x86_64-linux     | NixOS VPS          |
| `ru-vps`        | x86_64-linux     | NixOS VPS          |
| `us-vps`        | x86_64-linux     | NixOS VPS          |
| `router`        | mediatek/filogic | OpenWrt router     |

The laptop and VPS configurations use private flake inputs (`spectrum` and
`vpn`, respectively). [Secrets](secrets/) are encrypted with SOPS.

## Usage

```bash
just up                 # Update flake inputs
nh darwin switch .      # Apply on macOS
nh os switch .          # Apply on NixOS
just deploy nl-vps      # Deploy one VPS with Colmena
hosts/router/build.sh   # Build the OpenWrt image
just gc                 # Collect old generations
```

See the [justfile](justfile) for provisioning and other tasks.

## Configuration

Each [host](hosts/) selects **aspects**: groups of NixOS, nix-darwin and
Home Manager settings. For example, [the desktop](hosts/dfjay-desktop/default.nix)
selects:

```nix
aspects = with aspects; [ workstation linux-desktop games ];
```

- **Add a host:** create `hosts/<name>/default.nix`. See [nl-vps](hosts/nl-vps/default.nix)
  for a deployable server. The [router](hosts/router/) is managed separately.
- **Add a tool:** every Git-tracked `.nix` file under [modules/](modules/) is
  imported automatically. Multiple files can extend the same aspect, as in
  [Pi](modules/agents/pi/). Put standalone helpers in [lib/](lib/).
- **Compose aspects:** use `includes` with references, not strings. See
  [workstation](modules/workstation.nix) and [server](modules/server.nix).
- **Add a shared MCP server:** extend `programs.mcp.servers` in
  [mcp.nix](modules/agents/mcp.nix) for Claude Code and Pi.

## License

[MIT](LICENSE)
