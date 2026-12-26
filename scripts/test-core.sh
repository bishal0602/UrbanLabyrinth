#!/bin/sh
# Run the application navigation and explorer scripts without importing
# the full campus's art or audio. The actual campus entry point has its own
# integration test in src/tests/test_campus_explorer.tscn.
set -eu
cd "$(dirname "$0")/.."
GODOT_BIN=${GODOT_BIN:-godot}
case "$("$GODOT_BIN" --version)" in
  4.2.*) ;;
  *) echo "Use Godot 4.2.x for this project." >&2; exit 1 ;;
esac
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir -p "$tmp/scripts" "$tmp/scenes" "$tmp/tests"
for name in algorithms car events main campus_explorer campus_walker; do
  cp "src/scripts/$name.gd" "$tmp/scripts/"
done
cp src/scenes/car.tscn "$tmp/scenes/"
cp src/tests/test_navigation.gd src/tests/test_navigation.tscn src/tests/test_campus_explorer_core.gd src/tests/test_campus_explorer_core.tscn "$tmp/tests/"
cat > "$tmp/project.godot" <<'CONFIG'
config_version=5
[application]
config/name="UrbanLabyrinth Core Tests"
run/main_scene="res://tests/test_navigation.tscn"
config/features=PackedStringArray("4.2", "GL Compatibility")
[autoload]
Algorithms="*res://scripts/algorithms.gd"
Events="*res://scripts/events.gd"
[input]
front={"deadzone":0.5,"events":[]}
back={"deadzone":0.5,"events":[]}
left={"deadzone":0.5,"events":[]}
right={"deadzone":0.5,"events":[]}
shift={"deadzone":0.5,"events":[]}
park={"deadzone":0.5,"events":[]}
go_back={"deadzone":0.5,"events":[]}
exit={"deadzone":0.5,"events":[]}
[rendering]
renderer/rendering_method="gl_compatibility"
CONFIG
run_test() {
  scene="$1"
  expected="$2"
  if ! "$GODOT_BIN" --headless --audio-driver Dummy --path "$tmp" --quit-after 2400 "$scene" > "$tmp/result.log" 2>&1; then
    cat "$tmp/result.log"
    exit 1
  fi
  cat "$tmp/result.log"
  grep -Fq "$expected" "$tmp/result.log"
}
run_test res://tests/test_navigation.tscn "Navigation regression: PASS"
run_test res://tests/test_campus_explorer_core.tscn "Campus explorer core regression: PASS"
