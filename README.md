# NoDisLinkedIn

A lightweight, distraction-free iOS tweak for LinkedIn built with Theos (`internal` Logos generator — zero CydiaSubstrate dependency). Designed for sideloading on jailed iOS devices.

## Features

- **Home Feed Permanently Removed**: Hides and disables scrolling on the Home tab feed and replaces it with a clean Focus Mode view while keeping Search, Network, Notifications, Jobs, Messaging, and Profile intact.
- **Shorts / Video Tab Permanently Removed**: Hides the Video/Shorts tab from the bottom navigation bar, blocks selection, and evenly re-spaces the remaining 4 tabs (`Home`, `Network`, `Notifications`, `Jobs`).
- **Custom Accent Colors (Red Default)**: Dynamically remaps LinkedIn brand blues across buttons, labels, attributed text, switches, and tints in both Light and Dark Mode. Includes 9 presets: Red (Default), Blue, Purple, Pink, Orange, Teal, Gold, Monochrome, and Default LinkedIn Blue.
- **Optional AMOLED Dark Mode**: Pure `#000000` black surfaces in Dark Mode using dynamic `UIColor` providers (never affects Light Mode).
- **In-App Settings**: Open **NoDisLinkedIn Settings** directly from the Focus Mode button on the Home tab or with a **3-finger long press** anywhere in the app.
- **Sideloading Compatibility Fix**: Bypasses the `SecRequestSharedWebCredential` launch crash caused by wildcard `com.apple.developer.associated-domains` provisioning profiles (patches `VoyagerLibs.framework` at `0x4621ac` and includes a PAC-safe GOT + App Group fallback in `AppGroupFix.xm`).

## Building

Requires macOS, [Theos](https://theos.dev) with an iOS SDK (e.g. `iPhoneOS16.2.sdk`), `python3`, and your own decrypted LinkedIn `.ipa` placed in the parent directory as `com.linkedin.LinkedIn-9.1.594-Decrypted.ipa`.

```bash
export THEOS=/path/to/theos
bash build.sh
```

The script compiles `NoDisLinkedIn.dylib`, injects it into `LinkedIn`, patches `VoyagerLibs`, ad-hoc signs all modified binaries, and outputs `../NoDisLinkedIn_9.1.594.ipa` ready to sign and install with your sideloading tool.
