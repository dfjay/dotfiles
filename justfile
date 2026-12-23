# Update all the flake inputs
[group('nix')]
up:
  #!/usr/bin/env bash
  if github_token=$(gh auth token --hostname github.com 2>/dev/null); then
    export NIX_CONFIG="${NIX_CONFIG:-}"$'\n'"extra-access-tokens = github.com=$github_token"
  fi
  exec nix flake update

# Update all the flake inputs and apply the current system configuration
[group('nix')]
upgrade *args:
  #!/usr/bin/env bash
  set -euo pipefail

  case "$(uname -s)" in
    Darwin) nh darwin switch --update . {{args}} ;;
    Linux) nh os switch --update . {{args}} ;;
    *) echo "Unsupported OS: $(uname -s)" >&2; exit 1 ;;
  esac

# Run nix or nh with the local private Git checkouts instead of the locked inputs
[group('nix')]
[positional-arguments]
local +command:
  #!/usr/bin/env bash
  set -euo pipefail
  overrides=()
  for input in vpn spectrum; do
    if [[ ! -e "private/$input/.git" ]]; then
      echo "Missing Git checkout: private/$input (see README.md)" >&2
      exit 1
    fi
    repo=$(realpath "private/$input")
    overrides+=(--override-input "$input" "$repo")
  done
  exec "$@" --no-write-lock-file "${overrides[@]}"

# List all generations of the system profile
[group('nix')]
history:
  nix profile history --profile /nix/var/nix/profiles/system

# Garbage collect all unused nix store entries
[group('nix')]
gc:
  nh clean all --keep-since 7d --keep 5

# Show all the auto gc roots in the nix store
[group('nix')]
gcroot:
  ls -al /nix/var/nix/gcroots/auto/

# Install NixOS on a fresh VPS: wipes the disk, records facter.json and installs the sops age key
# Usage: just provision us-vps root@89.23.45.67 [--no-disko-deps on ~1 GB RAM]
[group('vps')]
provision host target *args:
  #!/usr/bin/env bash
  set -euo pipefail
  root=$(mktemp -d)
  trap 'rm -rf "$root"' EXIT
  install -d -m755 "$root/var/lib/sops-nix"
  (umask 077; sops decrypt --extract '["age_key"]' {{quote("secrets/" + host + ".yaml")}} > "$root/var/lib/sops-nix/key.txt")
  age-keygen -y "$root/var/lib/sops-nix/key.txt" >/dev/null
  nixos-anywhere \
    --flake ".#{{host}}" \
    --target-host "{{target}}" \
    --copy-host-keys \
    --ssh-option AddKeysToAgent=no \
    --generate-hardware-config nixos-facter "hosts/{{host}}/facter.json" \
    --extra-files "$root" \
    {{args}}
  echo "✓ {{host}} installed; commit hosts/{{host}}/facter.json"

# Provision sops age key to a remote host
# Usage: just provision-keys us-vps root@89.23.45.67
[group('vps')]
provision-keys host target:
  #!/usr/bin/env bash
  set -euo pipefail
  key=$(sops decrypt --extract '["age_key"]' {{quote("secrets/" + host + ".yaml")}})
  age-keygen -y <<<"$key" >/dev/null
  # An interrupted SSH stream can look like a successful, but short, write to tee.
  digest=$(sha256sum <<<"$key")
  printf '%s\n%s\n' "${digest%% *}" "$key" | ssh -T -- {{quote(target)}} '
    set -eu
    read -r digest
    dir=/var/lib/sops-nix
    sudo -n mkdir -p "$dir"
    tmp=$(sudo -n mktemp "$dir/.key.XXXXXXXX")
    trap "sudo -n rm -f -- $tmp" EXIT
    sudo -n tee "$tmp" >/dev/null
    printf "%s  %s\n" "$digest" "$tmp" | sudo -n sha256sum --check --status
    sudo -n mv -fT -- "$tmp" "$dir/key.txt"
  '
  echo "✓ age key provisioned on" {{quote(target)}}

# Generate facter.json from a remote host
# Usage: just facter-remote us-vps root@89.23.45.67
[group('vps')]
facter-remote host target:
  ssh {{target}} 'nix --extra-experimental-features "nix-command flakes" run github:numtide/nixos-facter -- -o /tmp/facter.json'
  scp {{target}}:/tmp/facter.json hosts/{{host}}/facter.json
  echo "✓ hosts/{{host}}/facter.json updated"

# Deploy config to VPS via colmena (keys are provisioned separately)
# Usage: just deploy us-vps
[group('vps')]
deploy host *args:
  #!/usr/bin/env bash
  set -euo pipefail
  colmena apply --on {{host}} {{args}}

# Deploy over a public address, for when Tailscale is down or not up yet
# Usage: just deploy-ip us-vps 66.135.18.247
[group('vps')]
deploy-ip host addr *args:
  nh os switch . \
    --hostname "{{host}}" \
    --target-host "dfjay@{{addr}}" \
    --elevation-strategy passwordless \
    {{args}}

# Regenerate facter.json for the current host
# Usage: just facter dfjay-desktop
[group('nix')]
facter host:
  sudo nix run github:numtide/nixos-facter -- -o hosts/{{host}}/facter.json
  sudo chown $(id -u):$(id -g) hosts/{{host}}/facter.json
  @echo "✓ hosts/{{host}}/facter.json updated"

# Build OpenWrt sysupgrade image for GL-MT6000
[group('router')]
router-build:
  hosts/router/build.sh

# Deploy firmware to router via sysupgrade
[group('router')]
router-deploy:
  scp result/sysupgrade.bin root@192.168.1.1:/tmp/firmware.bin
  ssh root@192.168.1.1 'sysupgrade -n /tmp/firmware.bin'
