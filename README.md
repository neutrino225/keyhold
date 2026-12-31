<p align="center">
  <img src="docs/brand/icon.png" width="112" height="112" alt="Keyhold icon">
</p>

<h1 align="center">Keyhold</h1>

<p align="center"><strong>Lock your Mac's keyboard so you can clean it.</strong></p>

<p align="center">
  <a href="https://github.com/neutrino225/keyhold/releases/latest/download/Keyhold.zip"><strong>Download for Mac</strong></a>
  &nbsp;·&nbsp; <a href="https://keyholdapp.vercel.app/">Website</a>
  &nbsp;·&nbsp; <a href="https://github.com/neutrino225/keyhold/releases">All versions</a>
  &nbsp;·&nbsp; <a href="https://github.com/neutrino225/keyhold/issues">Report a problem</a>
</p>

<p align="center">
  <a href="https://github.com/neutrino225/keyhold/releases/latest"><img src="https://img.shields.io/github/v/release/neutrino225/keyhold?label=latest&color=1a1a1a" alt="Latest release"></a>
  <a href="https://github.com/neutrino225/keyhold/releases"><img src="https://img.shields.io/github/downloads/neutrino225/keyhold/total?color=1a1a1a" alt="Downloads"></a>
  <a href="https://github.com/neutrino225/keyhold/actions/workflows/ci.yml"><img src="https://github.com/neutrino225/keyhold/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
</p>

<p align="center">Free. macOS 26 or later. Apple silicon and Intel.</p>

<p align="center">
  <a href="https://keyholdapp.vercel.app/">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/hero-dark.png">
      <img src="docs/screenshots/hero-light.png" width="880" alt="A cloth wiping a MacBook keyboard while Keyhold shows Keyboard locked and nothing is typed into the note that is open">
    </picture>
  </a>
</p>

Crumbs under the keys, a smudged trackpad, a cat on the desk. Keyhold switches your keyboard off for
a moment so you can wipe it down without typing nonsense into whatever is open.

## How it works

1. Open Keyhold.
2. Hold **both ⌘ keys** for two seconds. A ring fills as you hold, then the keyboard locks.
3. Clean. Every key press is caught and counted, and nothing reaches your apps.
4. Hold both ⌘ keys again, or click **Unlock**, and you're back.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/ready-dark.png">
    <img src="docs/screenshots/ready-light.png" width="300" alt="Keyhold ready to lock">
  </picture>
  &nbsp;&nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/locked-dark.png">
    <img src="docs/screenshots/locked-light.png" width="300" alt="Keyhold with the keyboard locked">
  </picture>
</p>

You can [try it in your browser](https://keyholdapp.vercel.app/#demo) before you download it.

## Why it's safe to use

- **Your mouse and trackpad keep working**, so you can always click Unlock.
- **It unlocks by itself** after two minutes by default. You can change that or turn it off.
- **Quitting unlocks.** Closing the window, force-quitting, or putting the Mac to sleep all give the keyboard back.
- **Nothing runs in the background.** Keyhold is one window. Close it and it's gone.

## Install

1. [Download `Keyhold.zip`](https://github.com/neutrino225/keyhold/releases/latest/download/Keyhold.zip) and unzip it. Older versions are on the [releases page](https://github.com/neutrino225/keyhold/releases).
2. Drag **Keyhold** into your Applications folder and open it.
3. The first time, macOS will say it can't check the app, because Keyhold isn't notarised by Apple yet.
   Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.
4. Keyhold asks for **Accessibility** access, which macOS requires for any app that pauses the keyboard.
   Click **Open Settings**, switch Keyhold on, and you're ready.

Keyhold has no account, no analytics and makes no network connections.

## Good to know

- The Touch ID and power button can't be blocked by any app, so avoid pressing it while you clean.
- Keys typed into a password field are protected by macOS and can't be intercepted either.
- Keyhold only blocks the keyboard. To clean the trackpad or screen, lock the Mac instead.

## For developers

The website at [keyholdapp.vercel.app](https://keyholdapp.vercel.app/) is the static page in [`site/`](site), deployed to Vercel with `vercel deploy --prod` from that folder.

Keyhold is a small native SwiftUI app with no dependencies. Build steps, tests and the end-to-end
self-test are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md); the brand guide is in [docs/BRAND.md](docs/BRAND.md).
