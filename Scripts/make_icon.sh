#!/bin/sh
# Regenerates every AppIcon size, and the README image, from docs/brand/icon.svg.
set -eu
cd "$(dirname "$0")/.."
set_dir="Keyhold/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$set_dir"
master="$set_dir/icon_512x512@2x.png"
DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" \
    xcrun swift Scripts/make_icon.swift docs/brand/icon.svg "$master"
sips -z 256 256 "$master" --out docs/brand/icon.png >/dev/null

entries=""
for points in 16 32 128 256 512; do
    for scale in 1 2; do
        suffix=""
        [ "$scale" = 2 ] && suffix="@2x"
        name="icon_${points}x${points}${suffix}.png"
        pixels=$((points * scale))
        [ "$set_dir/$name" = "$master" ] || sips -z "$pixels" "$pixels" "$master" --out "$set_dir/$name" >/dev/null
        entries="$entries    { \"idiom\" : \"mac\", \"size\" : \"${points}x${points}\", \"scale\" : \"${scale}x\", \"filename\" : \"$name\" },
"
    done
done
printf '{\n  "images" : [\n%s\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' "${entries%,
}" > "$set_dir/Contents.json"
