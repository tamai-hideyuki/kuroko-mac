#!/bin/bash
# お試しアプリを組み立てて署名する。出来上がりは build/ の中だけ。
set -euo pipefail
cd "$(dirname "$0")"

identity=$(security find-identity -v -p codesigning | awk '$1 == "1)" { print $2; exit }')
if [ -z "$identity" ]; then
  echo "署名用の証明書が見つかりません" >&2
  exit 1
fi

app="build/KurokoTrial.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>local.kuroko.trial</string>
  <key>CFBundleName</key><string>KurokoTrial</string>
  <key>CFBundleExecutable</key><string>KurokoTrial</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.0.0</string>
  <key>CFBundleVersion</key><string>1</string>
</dict>
</plist>
PLIST
# 毎回ちがう中身にして、組み立て直しても許可が残るかを見られるようにする
plutil -replace CFBundleVersion -string "$(date +%s)" "$app/Contents/Info.plist"
swiftc main.swift -o "$app/Contents/MacOS/KurokoTrial"
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
echo "OK: $app"
