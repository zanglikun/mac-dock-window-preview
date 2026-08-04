#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
app_dir="$project_dir/dist/窗口悬浮预览.app"
contents_dir="$app_dir/Contents"

cd "$project_dir"
swift build -c release

mkdir -p "$contents_dir/MacOS"
mkdir -p "$contents_dir/Resources"
cp ".build/release/DockWindowPreview" "$contents_dir/MacOS/DockWindowPreview"
cp "Resources/Info.plist" "$contents_dir/Info.plist"
cp "Resources/AppIcon.icns" "$contents_dir/Resources/AppIcon.icns"
codesign --force --deep --sign - \
  --requirements '=designated => identifier "com.zanglikun"' \
  "$app_dir"

echo "$app_dir"
