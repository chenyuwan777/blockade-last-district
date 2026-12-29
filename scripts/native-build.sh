#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot_bin="${GODOT_BIN:-$project_root/tools/Godot.app/Contents/MacOS/Godot}"
build_dir="$project_root/builds"
app_output="$build_dir/Blockade-v0.14.27.app"
zip_output="$build_dir/Blockade-v0.14.27-macOS.zip"

if [[ "$(uname -s)" != Darwin ]]; then
  printf 'This packaging script requires macOS (ditto and codesign).\n' >&2
  exit 1
fi
if [[ ! -x "$godot_bin" ]]; then
  printf 'Godot executable not found: %s\nSet GODOT_BIN to the Godot 4.7.2 editor executable.\n' "$godot_bin" >&2
  exit 1
fi
if [[ ! -s "$project_root/tools/templates/macos.zip" ]]; then
  printf 'Missing Godot 4.7.2 macOS template: tools/templates/macos.zip\n' >&2
  exit 1
fi
for notice in Sentinel-Sources.txt Infinite-Scan_License.txt Godot-LICENSE.txt Godot-COPYRIGHT.txt SOURCES.txt Characters-CC0.txt Characters-SOURCES.txt City-Downtown-License.txt City-Sources.txt Interiors-Sources.txt Street-Props-Sources.txt Adult-Base-License.txt Adult-Outfits-License.txt Adult-Animations-License.txt Adult-Zombies-License.txt Adult-Sources.txt Scanned-Surfaces-Sources.txt Field-Art-Sources.txt MakeHuman-Assets-CC0.txt Realistic-Characters-Sources.txt Audio-Sources.txt; do
  if [[ ! -s "$project_root/native/assets/licenses/$notice" ]]; then
    printf 'Required attribution is missing: %s\n' "$notice" >&2
    exit 1
  fi
done
if pgrep -f '/Blockade-v0[.]14[.]26[.]app/Contents/MacOS/' >/dev/null; then
  printf 'Close Blockade-v0.14.27.app before replacing this build. Older builds are left untouched.\n' >&2
  exit 1
fi

mkdir -p "$build_dir"
staging_dir="$(mktemp -d "$build_dir/.native-build.XXXXXX")"
trap 'rm -rf "$staging_dir"' EXIT

# Import first so a fresh checkout can be exported without opening the editor.
"$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --editor --import --log-file "$staging_dir/import.log" 2>&1 | tee "$staging_dir/import.out"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$staging_dir/import.out"; then
  exit 1
fi
"$godot_bin" --headless --audio-driver Dummy --path "$project_root/native" --export-release macOS "$staging_dir/export.zip" --log-file "$staging_dir/export.log" 2>&1 | tee "$staging_dir/export.out"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR:' "$staging_dir/export.out"; then
  exit 1
fi

ditto -x -k "$staging_dir/export.zip" "$staging_dir/unpacked"
shopt -s nullglob
exported_apps=("$staging_dir/unpacked/"*.app)
if [[ ${#exported_apps[@]} -ne 1 ]]; then
  printf 'Expected one application in the Godot export, found %s.\n' "${#exported_apps[@]}" >&2
  exit 1
fi
prepared_app="$staging_dir/Blockade-v0.14.27.app"
mv "${exported_apps[0]}" "$prepared_app"

# Keep readable copies outside the PCK as well as the res:// license resources.
mkdir -p "$prepared_app/Contents/Resources/ThirdPartyNotices"
cp "$project_root/native/assets/licenses/"*.txt "$prepared_app/Contents/Resources/ThirdPartyNotices/"
codesign --force --deep --sign - "$prepared_app"
codesign --verify --deep --strict "$prepared_app"
# Reject packs with missing dynamic dependencies before publishing.
# A zero process status alone does not indicate that the scene loaded.
binaries=("$prepared_app/Contents/MacOS/"*)
[[ ${#binaries[@]} -eq 1 ]]
"${binaries[0]}" --headless --audio-driver Dummy --log-file "$staging_dir/preview.log" --quit-after 10 2>&1 | tee "$staging_dir/preview.out"
if grep -Eq 'ERROR:|Parse Error:' "$staging_dir/preview.out" || ! grep -q 'FIRST NIGHT READY' "$staging_dir/preview.out"; then
  printf 'The packaged apartment scene failed its headless startup check.\n' >&2
  exit 1
fi
ditto -c -k --sequesterRsrc --keepParent "$prepared_app" "$staging_dir/Blockade-v0.14.27-macOS.zip"

# Only replace our versioned output after the new bundle and signature validate.
# Earlier Blockade.app, Blockade-v0.3.app and Blockade.zip are never modified.
if [[ -e "$app_output" ]]; then
  mv "$app_output" "$staging_dir/previous.app"
fi
if ! mv "$prepared_app" "$app_output"; then
  if [[ -e "$staging_dir/previous.app" ]]; then
    mv "$staging_dir/previous.app" "$app_output"
  fi
  exit 1
fi
mv -f "$staging_dir/Blockade-v0.14.27-macOS.zip" "$zip_output"
printf 'Built application: %s\nDistribution archive: %s\n' "$app_output" "$zip_output"
