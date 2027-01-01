#!/bin/bash
#	pages.sh <new folder>:  builds pages.m as an application, opens it, and takes pictures of the screen
OUT="$1"; mkdir -p "$OUT/pages.app/Contents/MacOS" "$OUT/pictures"
cat > "$OUT/pages.app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
	<key>CFBundleIdentifier</key><string>org.example.pages-experiment</string>
	<key>CFBundleName</key><string>pages</string>
	<key>CFBundleExecutable</key><string>pages</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
clang -fobjc-arc -framework Cocoa -framework WebKit -framework QuartzCore "$(dirname "$0")/pages.m" -o "$OUT/pages.app/Contents/MacOS/pages" || exit 3
open -W -n --stdout "$OUT/output.txt" --stderr "$OUT/output.txt" "$OUT/pages.app" --args 12 &
sleep 5
screencapture -x "$OUT/pictures/pages-after-5-seconds.png"
sleep 5
screencapture -x "$OUT/pictures/pages-after-10-seconds.png"
wait
cat "$OUT/output.txt"
