#!/bin/bash
# Exports Ponente.app for Apple silicon into export/. Needs the Godot 4.7 macOS export template.
set -e; cd "$(dirname "$0")/.."; mkdir -p export; rm -rf export/Ponente.app export/Ponente.zip
godot --headless --path . --export-release macOS export/Ponente.zip; cd export; ditto -x -k Ponente.zip .; B=Ponente.app/Contents/MacOS/Ponente
lipo "$B" -thin arm64 -output "$B.thin"; mv "$B.thin" "$B"; chmod +x "$B"
codesign --force --deep -s - --entitlements /dev/stdin Ponente.app <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>com.apple.security.cs.disable-library-validation</key><true/></dict></plist>
P
codesign --verify --deep Ponente.app; rm Ponente.zip; ditto -c -k --keepParent Ponente.app Ponente.zip; du -sh Ponente.app Ponente.zip
