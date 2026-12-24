#!/bin/bash
# ヘルパーと小窓を組み立てて署名する。出来上がりは build/ の中だけ。
# 小窓だけなら ./build.sh window
set -euo pipefail
cd "$(dirname "$0")"

identity=$(security find-identity -v -p codesigning | awk '$1 == "1)" { print $2; exit }')
if [ -z "$identity" ]; then
  echo "署名用の証明書が見つかりません" >&2
  exit 1
fi

build() { # アプリの名前 Info.plist
  local app="build/$1.app"
  swift build -c release --product "$1"
  mkdir -p "$app/Contents/MacOS"
  cp "$2" "$app/Contents/Info.plist"
  cp "$(swift build -c release --show-bin-path)/$1" "$app/Contents/MacOS/$1"
  # 小窓は「OK」を伝えるので、ほかのプログラムが中に入り込めない印（runtime）も付ける
  if [ "$1" = KurokoWindow ]; then codesign --force --options runtime --sign "$identity" "$app"
  else codesign --force --sign "$identity" "$app"; fi
  codesign --verify --strict "$app"
  echo "OK: helper/$app"
}

if [ "${1:-}" != window ]; then build KurokoHelper Info.plist; fi
build KurokoWindow Window-Info.plist
