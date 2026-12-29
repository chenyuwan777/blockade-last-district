#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot_bin="${GODOT_BIN:-$project_root/tools/Godot.app/Contents/MacOS/Godot}"

if [[ ! -x "$godot_bin" ]]; then
  printf 'Godot executable not found: %s\nSet GODOT_BIN to the Godot 4.7.2 editor executable.\n' "$godot_bin" >&2
  exit 1
fi

check_log="$(mktemp "${TMPDIR:-/tmp}/siege-native-check.XXXXXX")"
trap 'rm -f "$check_log" "$check_log.import" "$check_log.test"' EXIT

# Import first so headless script execution also works on a fresh checkout.
"$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --editor --import --log-file "$check_log" 2>&1 | tee "$check_log.import"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$check_log.import"; then
  rm -f "$check_log.import"
  exit 1
fi
rm -f "$check_log.import"

for suite in test_orders test_relief test_shelter test_rounds test_detail test_stride test_stair_load test_turn test_bearing test_aid test_grapple test_impact test_rainwear test_rain test_dining test_stair_glass test_door_contact test_panel test_feet test_medic test_gate test_duo test_grip test_eyes test_night test_ten_nights test_live_nights test_crowd test_transition test_corner test_sentinel test_hold test_simulation test_interface test_lifecycle test_operations test_command_feedback test_command_ui test_audio test_street_life test_field_art test_escort test_camera_tracks test_field_medicine test_escort_ui; do
  "$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --script "res://tests/$suite.gd" --log-file "$check_log" 2>&1 | tee "$check_log.test"
  if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$check_log.test"; then
    exit 1
  fi
done
