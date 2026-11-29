#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl git coreutils gnused nix python3

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
DEFAULT_NIX="$REPO_ROOT/pkgs/antigravity-cli/default.nix"
BASE_URL="https://storage.googleapis.com/antigravity-public/antigravity-cli"

if [[ ! -f "$DEFAULT_NIX" ]]; then
  echo "Error: $DEFAULT_NIX not found." >&2
  exit 1
fi

current_version="$(sed -n 's/^[[:space:]]*version = "\([^"]*\)";/\1/p' "$DEFAULT_NIX" | head -n1)"
echo "Current version: ${current_version:-<unknown>}"

if [[ -n "${ANTIGRAVITY_CLI_VERSION_OVERRIDE:-}" ]]; then
  target_version="${ANTIGRAVITY_CLI_VERSION_OVERRIDE#v}"
  echo "Using override version: ${target_version}"
else
  target_version="$(curl -fsSL "$BASE_URL/latest" | tr -d '[:space:]')"
  if [[ -z "$target_version" ]]; then
    echo "Error: failed to resolve latest version." >&2
    exit 1
  fi
  echo "Latest version: ${target_version}"
fi

is_truthy() {
  case "${1:-}" in
    1|true|yes|y)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

if [[ "$target_version" == "$current_version" ]] && ! is_truthy "${ANTIGRAVITY_CLI_REFRESH_HASHES:-0}"; then
  echo "Already on latest version; nothing to update."
  echo "Set ANTIGRAVITY_CLI_REFRESH_HASHES=1 to recompute hashes."
  exit 0
fi

manifest_json="$(curl -fsSL "$BASE_URL/$target_version/manifest.json")"

MANIFEST_JSON="$manifest_json" \
python3 - "$DEFAULT_NIX" "$BASE_URL" "$target_version" <<'PY'
import json
import os
import pathlib
import re
import subprocess
import sys

default_nix = pathlib.Path(sys.argv[1])
base_url = sys.argv[2]
target_version = sys.argv[3]

manifest = json.loads(os.environ["MANIFEST_JSON"])
manifest_version = manifest.get("version") or ""
if not manifest_version:
    sys.exit("Error: failed to read manifest version.")

if manifest_version != target_version:
    print(
        f"Warning: manifest version ({manifest_version}) differs from target ({target_version}).",
        file=sys.stderr,
    )

platforms = {
    "x86_64-linux": "linux-x64",
    "aarch64-linux": "linux-arm",
    "aarch64-darwin": "darwin-arm",
}

manifest_platforms = manifest.get("platforms")
if not isinstance(manifest_platforms, dict):
    sys.exit("Error: manifest has no platforms object.")

resolved = {}
print("Collecting platform URLs and hashes from manifest...")
for system, platform_key in platforms.items():
    entry = manifest_platforms.get(platform_key)
    if not isinstance(entry, dict):
        sys.exit(f"Error: platform {platform_key} missing from manifest.")

    url = entry.get("url") or ""
    checksum = entry.get("sha512") or ""
    if not url.startswith(f"{base_url}/"):
        sys.exit(f"Error: unexpected URL for {platform_key}: {url!r}")
    if not re.fullmatch(r"[0-9a-fA-F]{128}", checksum):
        sys.exit(f"Error: invalid sha512 checksum for {platform_key}: {checksum!r}")

    sri_hash = subprocess.check_output(
        ["nix", "hash", "convert", "--to", "sri", "--hash-algo", "sha512", checksum],
        text=True,
    ).strip()
    resolved[system] = (url, sri_hash)
    print(f"  {system} ({platform_key}): {sri_hash}")

print(f"Updating {default_nix}...")
text = default_nix.read_text()

text, count = re.subn(
    r'(^[ \t]*version = ")[^"]*(";)',
    lambda match: f"{match.group(1)}{manifest_version}{match.group(2)}",
    text,
    count=1,
    flags=re.M,
)
if count == 0:
    sys.exit("Error: failed to update version field in default.nix.")

for system, (url, sri_hash) in resolved.items():
    pattern = (
        r'(%s = \{\s*url = ")([^"]*)(";\s*hash = ")([^"]*)(";)'
        % re.escape(system)
    )
    text, count = re.subn(
        pattern,
        lambda match, u=url, h=sri_hash: f"{match.group(1)}{u}{match.group(3)}{h}{match.group(5)}",
        text,
        count=1,
        flags=re.S,
    )
    if count == 0:
        sys.exit(f"Error: failed to update source entry for {system}.")

default_nix.write_text(text)
PY

if is_truthy "${ANTIGRAVITY_CLI_UPDATE_VERIFY:-0}"; then
  echo "Verifying updated package..."
  nix build --no-link --no-write-lock-file "path:$REPO_ROOT#antigravity-cli"
else
  echo "Skipping package build verification. Set ANTIGRAVITY_CLI_UPDATE_VERIFY=1 to enable it."
fi

echo "Update complete: ${target_version}"
