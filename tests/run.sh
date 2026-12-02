#!/usr/bin/env bash
# Runs BitKiln's tests headless: tests/run.sh /path/to/godot [test_name ...]
# Builds a throwaway project around addons/bitkiln and this folder, so nothing is written
# into the repository. With no names, runs every tests/test_*.gd.
set -u
godot=${1:?usage: tests/run.sh /path/to/godot [test_name ...]}
shift
here=$(cd "$(dirname "$0")" && pwd)
project=$(mktemp -d)
trap 'rm -rf "$project"' EXIT
mkdir -p "$project/addons"
ln -s "$here/../addons/bitkiln" "$project/addons/bitkiln"
ln -s "$here" "$project/tests"
cat > "$project/project.godot" <<'PROJECT'
config_version=5

[application]
config/name="BitKiln Tests"

[editor_plugins]
enabled=PackedStringArray("res://addons/bitkiln/plugin.cfg")
PROJECT
# Import once so class names are registered.
"$godot" --headless --path "$project" --editor --quit >/dev/null 2>&1
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
	for file in "$here"/test_*.gd; do names+=("$(basename "$file" .gd)"); done
fi
failed=0
for name in "${names[@]}"; do
	output=$("$godot" --headless --path "$project" --script "res://tests/$name.gd" 2>&1)
	if echo "$output" | grep -q "^FAILURES: 0$"; then
		echo "ok    $name"
	else
		echo "FAIL  $name"
		echo "$output" | grep -E "FAIL:|SCRIPT ERROR|Parse Error|FAILURES" | sed 's/^/      /'
		failed=1
	fi
done
exit $failed
