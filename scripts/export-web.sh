#!/bin/sh
# Export the checked-in silent browser preview, using the official Godot
# editor and matching export templates installed by the developer.
set -eu
cd "$(dirname "$0")/.."
GODOT_BIN=${GODOT_BIN:-godot}
version=$("$GODOT_BIN" --version)
case "$version" in
  4.2.*) ;;
  *) printf 'Expected Godot 4.2.x; found %s. Use matching export templates.\n' "$version" >&2; exit 1 ;;
esac
mkdir -p exports/web
stage=$(mktemp -d "$(pwd)/exports/web-build.XXXXXX")
trap 'rm -rf "$stage"' EXIT HUP INT TERM
if [ "${SKIP_IMPORT:-0}" != "1" ]; then
  # Some existing grass shaders report errors with the headless dummy
  # renderer after importing assets successfully. Export into a fresh
  # directory and verify the actual output rather than using stale files.
  if ! "$GODOT_BIN" --headless --audio-driver Dummy --path src --editor --import; then
    printf 'The headless import reported errors. Attempting a fresh export; verify the runtime below.\n' >&2
  fi
fi
"$GODOT_BIN" --headless --audio-driver Dummy --path src --export-release Web "$stage/index.html"
for artifact in index.html index.js index.wasm index.pck; do
  if [ ! -s "$stage/$artifact" ]; then
    printf 'Missing export artifact: %s\n' "$artifact" >&2
    exit 1
  fi
done
python3 scripts/check-web-pck.py "$stage/index.pck"
cp "$stage"/* exports/web/
printf 'Export ready in exports/web. Run: python3 scripts/serve-web.py\n'
