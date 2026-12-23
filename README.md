# Keyhold

Locks the keyboard so you can clean it. Open Keyhold, hold **both ⌘ keys** for two
seconds to lock, and again to unlock. Quit it when you're done; nothing stays
running in the background. The mouse and trackpad keep working throughout.

Requires macOS 26, Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Build and test

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodegen generate
xcodebuild -project Keyhold.xcodeproj -scheme Keyhold -configuration Debug -derivedDataPath build build
xcodebuild -project Keyhold.xcodeproj -scheme Keyhold -configuration Debug -derivedDataPath build test
```

Tests compile the lock logic directly and never launch the app or create an event tap.

`Scripts/make_icon.sh` regenerates the app icon.

## Run

```sh
open build/Build/Products/Debug/Keyhold.app
```

Keyhold is one window. Closing it quits the app.

## Grant Accessibility access

On first run, click **Open Settings** and switch Keyhold on under
System Settings → Privacy & Security → Accessibility. Keyhold notices within a second.

**You have to do this again after every rebuild that changes the binary.** The app
is ad-hoc signed, so macOS treats a new build as a different app. If Keyhold is
listed and switched on but still says access is missing, remove it from the list
with the − button and add it again (or run `tccutil reset Accessibility local.keyhold.app`).

## Getting the keyboard back

Hold both ⌘ keys, click **Unlock** in the window, or wait
for auto-unlock (2 minutes by default). Quitting or force-quitting Keyhold also
returns the keyboard, as does putting the Mac to sleep.

## Limits

The Touch ID / power button and keys typed while macOS secure input is on
(password fields) can't be intercepted by any app.

## End-to-end test

Debug builds include a self-test that drives the real event tap: Keyhold posts
synthetic key events (F19 and the two ⌘ keys) and checks, with a second
listen-only tap, which ones get through.

```sh
Scripts/e2e.sh
```

Keyhold needs Accessibility access first. The run takes about 25 seconds and
locks the keyboard for a few seconds at a time. It cannot cover the physical
keyboard, so try the real ⌘ + ⌘ hold once by hand as well.
