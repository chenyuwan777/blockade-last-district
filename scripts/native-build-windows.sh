#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot_bin="${GODOT_BIN:-$project_root/tools/Godot.app/Contents/MacOS/Godot}"
template_archive="$project_root/tools/downloads/Godot_v4.7.2-stable_export_templates.tpz"
template_dir="$project_root/tools/templates"
template_output="$template_dir/windows_release_x86_64.exe"
build_dir="$project_root/builds"
package_name="Blockade-v0.14.26-Windows-x86_64"
package_output="$build_dir/$package_name"
zip_output="$build_dir/$package_name.zip"
prepare_only=false

if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --prepare-only ) ]]; then
  printf 'Usage: %s [--prepare-only]\n' "$0" >&2
  exit 2
fi
if [[ $# -eq 1 ]]; then prepare_only=true; fi
for command_name in unzip zip; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    printf 'Required packaging command not found: %s\n' "$command_name" >&2
    exit 1
  fi
done
if [[ ! -x "$godot_bin" ]]; then
  printf 'Godot executable not found: %s\nSet GODOT_BIN to the Godot 4.7.2 editor executable.\n' "$godot_bin" >&2
  exit 1
fi
for notice in Sentinel-Sources.txt Infinite-Scan_License.txt Godot-LICENSE.txt Godot-COPYRIGHT.txt SOURCES.txt Characters-CC0.txt Characters-SOURCES.txt City-Downtown-License.txt City-Sources.txt Interiors-Sources.txt Street-Props-Sources.txt Adult-Base-License.txt Adult-Outfits-License.txt Adult-Animations-License.txt Adult-Zombies-License.txt Adult-Sources.txt Scanned-Surfaces-Sources.txt Field-Art-Sources.txt MakeHuman-Assets-CC0.txt Realistic-Characters-Sources.txt Audio-Sources.txt; do
  if [[ ! -s "$project_root/native/assets/licenses/$notice" ]]; then
    printf 'Required attribution is missing: %s\n' "$notice" >&2
    exit 1
  fi
done

mkdir -p "$template_dir" "$build_dir"
staging_dir="$(mktemp -d "$build_dir/.native-windows-build.XXXXXX")"
trap 'rm -rf "$staging_dir"' EXIT

# Extract only the release template from the existing official archive.
# This does not install Wine, rcedit, an SDK or the remaining platform templates.
if [[ ! -s "$template_output" ]]; then
  if [[ ! -s "$template_archive" ]]; then
    printf 'Missing official template archive: %s\n' "$template_archive" >&2
    exit 1
  fi
  template_version="$(unzip -p "$template_archive" templates/version.txt)"
  if [[ "$template_version" != 4.7.2.stable ]]; then
    printf 'Expected export template 4.7.2.stable, found: %s\n' "$template_version" >&2
    exit 1
  fi
  unzip -p "$template_archive" templates/windows_release_x86_64.exe > "$staging_dir/windows_release_x86_64.exe"
  if [[ ! -s "$staging_dir/windows_release_x86_64.exe" ]]; then
    printf 'The archive does not contain a Windows x86_64 release template.\n' >&2
    exit 1
  fi
  mv "$staging_dir/windows_release_x86_64.exe" "$template_output"
fi
if $prepare_only; then
  printf 'Windows release template prepared: %s\nNo game import or export was run.\n' "$template_output"
  exit 0
fi

"$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --editor --import --log-file "$staging_dir/import.log" 2>&1 | tee "$staging_dir/import.out"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$staging_dir/import.out"; then exit 1; fi
prepared_package="$staging_dir/$package_name"
mkdir -p "$prepared_package"
"$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --export-release "Windows Desktop" "$prepared_package/Blockade.exe" --log-file "$staging_dir/export.log" 2>&1 | tee "$staging_dir/export.out"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$staging_dir/export.out"; then exit 1; fi
for output_name in Blockade.exe Blockade.pck; do
  if [[ ! -s "$prepared_package/$output_name" ]]; then
    printf 'Export is incomplete: missing %s\n' "$output_name" >&2
    exit 1
  fi
done
mkdir -p "$prepared_package/ThirdPartyNotices"
cp "$project_root/native/assets/licenses/"*.txt "$prepared_package/ThirdPartyNotices/"
cat > "$prepared_package/READ-ME.txt" <<'NOTICE'
Blockade 0.14.26 — Windows x86_64 development build

Extract the whole archive before launching Blockade.exe.
Keep Blockade.pck and ThirdPartyNotices next to the executable.
F1-F4 select a defender. 1-4 order a move. R repairs the gate.
Space starts or pauses. M switches drills. P opens the solo viewer. H toggles the interface.

This build is cross-exported from Godot 4.7.2. It is unsigned and has not
been tested on a Windows machine. It is not a finished Steam release.
The executable retains the export template's icon and file metadata;
the game version is recorded in the project and this notice.
NOTICE
(
  cd "$staging_dir"
  zip -q -r "$package_name.zip" "$package_name"
)
unzip -tq "$staging_dir/$package_name.zip"

# Publish only the versioned package; earlier builds remain intact.
if [[ -e "$package_output" ]]; then
  mv "$package_output" "$staging_dir/previous-package"
fi
if ! mv "$prepared_package" "$package_output"; then
  if [[ -e "$staging_dir/previous-package" ]]; then
    mv "$staging_dir/previous-package" "$package_output"
  fi
  exit 1
fi
mv -f "$staging_dir/$package_name.zip" "$zip_output"
printf 'Cross-exported Windows package: %s\nDistribution archive: %s\nWindows execution has not been tested.\n' "$package_output" "$zip_output"
