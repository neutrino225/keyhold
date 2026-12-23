# Developing Keyhold

Requires macOS 26, Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Build and test

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodegen generate
xcodebuild -project Keyhold.xcodeproj -scheme Keyhold -configuration Debug -derivedDataPath build build
xcodebuild -project Keyhold.xcodeproj -scheme Keyhold -configuration Debug -derivedDataPath build test
open build/Build/Products/Debug/Keyhold.app
```

Tests compile the lock logic directly and never launch the app or create an event tap.

Every push to `main` and every pull request is built and tested by GitHub Actions. Pushing a tag
such as `v1.0.1` builds the release app and publishes it as a GitHub release.

## Accessibility access after a rebuild

The app is ad-hoc signed, so macOS treats each new build as a different app and forgets the
Accessibility grant. If Keyhold is listed and switched on but still says access is missing, remove it
from the list with the − button and add it again, or run `tccutil reset Accessibility local.keyhold.app`.

## End-to-end test

Debug builds include a self-test that drives the real event tap: Keyhold posts synthetic key events
(F19 and the two ⌘ keys) and checks, with a second listen-only tap, which ones get through.

```sh
Scripts/e2e.sh
```

Keyhold needs Accessibility access first. The run takes about 25 seconds and locks the keyboard for a
few seconds at a time. It cannot cover the physical keyboard, so try the real ⌘ + ⌘ hold by hand too.

## Icon and brand

`Scripts/make_icon.sh` regenerates every icon size from `docs/brand/icon.svg`. The logo, colours and
voice are described in [BRAND.md](BRAND.md). The design is written up in [DESIGN.md](DESIGN.md).
