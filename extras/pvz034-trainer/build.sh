#!/bin/zsh
set -euo pipefail
repo_dir="$(cd "$(dirname "$0")/../.." && pwd)"
source_dir="$repo_dir/extras/pvz034-trainer"
app_dir="$repo_dir/builds/杂交版-v0.34-Mac辅助启动器.app"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources" /private/tmp/pvz-trainer-swift-cache
python3 "$source_dir/progression_catalog.py"
if [[ ! -f "$source_dir/generated/PlantsVsZombies.dll" ]]; then
  print -u2 'Build the verified private runtime patch with patcher/Patcher.csproj first.'
  exit 1
fi
swiftc -O -target arm64-apple-macosx12.0 -module-cache-path /private/tmp/pvz-trainer-swift-cache -framework AppKit -framework CryptoKit "$source_dir/Launcher.swift" -o "$app_dir/Contents/MacOS/PVZTrainer"
cp "$source_dir/trainer.gd" "$app_dir/Contents/Resources/trainer.gd"
cp "$source_dir/review.gd" "$app_dir/Contents/Resources/review.gd"
cp "$source_dir/progression.json" "$app_dir/Contents/Resources/progression.json"
cp "$source_dir/generated/PlantsVsZombies.dll" "$app_dir/Contents/Resources/runtime-patch.dll"
python3 - "$app_dir/Contents/Resources" <<'PY'
import hashlib,json,sys
from pathlib import Path
p=Path(sys.argv[1])
metadata={'original_sha256':'6ce204d5f8b8a8a67f3762c5500a5fd51810eccd8f6646f9462741c14164fddb',
          'patched_sha256':hashlib.sha256((p/'runtime-patch.dll').read_bytes()).hexdigest()}
(p/'patch.json').write_text(json.dumps(metadata,indent=2)+'\n')
PY
cp "$source_dir/使用说明.txt" "$app_dir/Contents/Resources/使用说明.txt"
cat > "$app_dir/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.pvz034.trainer.launcher</string>
<key>CFBundleExecutable</key><string>PVZTrainer</string>
<key>CFBundleName</key><string>杂交版 v0.34 辅助启动器</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.1.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
codesign --force --sign - --timestamp=none "$app_dir"
codesign --verify --deep --strict "$app_dir"
ditto -c -k --sequesterRsrc --keepParent "$app_dir" "$repo_dir/builds/杂交版-v0.34-Mac辅助启动器.zip"
ls -lh "$repo_dir/builds/杂交版-v0.34-Mac辅助启动器.zip"
