#!/bin/bash
# 页面脚本有语法错误就不打包
if command -v node >/dev/null; then J=$(mktemp -d)/x.js; python3 -I -c "import re,sys;open(sys.argv[1],'w').write('\n'.join(re.findall(r'<script>(.*?)</script>',open('ASCII图片生成.html').read(),re.S)))" "$J"; node --check "$J" || exit 1; fi

# 重新打包 App 到 ~/Applications/ASCII图片生成.app
set -e; cd "$(dirname "$0")"; [ -d sam/SAMDecoder.mlmodelc ] || swift sam.swift; T=$(mktemp -d); A="$T/ASCII图片生成.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources" "$T/i.iconset"
swiftc -O -o "$A/MacOS/zihui" main.swift
swift icon.swift "$T/i.png"; for s in 16 32 128 256 512; do sips -z $s $s "$T/i.png" --out "$T/i.iconset/icon_${s}x$s.png" >/dev/null; sips -z $((s*2)) $((s*2)) "$T/i.png" --out "$T/i.iconset/icon_${s}x$s@2x.png" >/dev/null; done
iconutil -c icns "$T/i.iconset" -o "$A/Resources/icon.icns"; cp ASCII图片生成.html Zihui.ttf ZihuiSym.ttf "$A/Resources/"
cat > "$A/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>CFBundleName</key><string>ASCII图片生成</string><key>CFBundleExecutable</key><string>zihui</string><key>CFBundleIdentifier</key><string>local.zihui</string><key>CFBundleIconFile</key><string>icon</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleVersion</key><string>1</string><key>LSMinimumSystemVersion</key><string>14.0</string><key>NSHighResolutionCapable</key><true/>
<key>CFBundleDocumentTypes</key><array><dict><key>CFBundleTypeName</key><string>图片</string><key>CFBundleTypeRole</key><string>Viewer</string><key>LSHandlerRank</key><string>Alternate</string><key>LSItemContentTypes</key><array><string>public.svg-image</string><string>public.image</string></array></dict></array></dict></plist>
P
for k in Encoder Prompt Decoder; do cp -R "sam/SAM$k.mlmodelc" "$A/Resources/"; done
codesign --force -s - "$T/ASCII图片生成.app"; mkdir -p ~/Applications; rm -rf ~/Applications/ASCII图片生成.app; cp -R "$T/ASCII图片生成.app" ~/Applications/; rm -rf "$T"; echo ok
