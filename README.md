# T3 UsageBar

A sleek, native macOS menu bar companion for [**T3 Code**](https://github.com/pingdotgg/t3code) that tracks your **Antigravity**, **Claude**, and **GPT / Codex** subscription quotas live—with an automatic **50% pixel explosion animation** when any subscription hits halfway.

## Features

- **Live Quota Tracking (Zero Extra Auth):** Reads T3 Code's local quota caches (`~/.t3/caches/antigravity.json`, `claudeAgent.json`, and `codex.json`) in real time using macOS file-system watching—no API keys or extra logins required.
- **Official Brand Logos:** Crisp official **Google Antigravity** (4-color gradient), **Claude** (`#D97757`), and **OpenAI / GPT** (adaptive monochrome) logos in both the menu bar and popover.
- **Per-Lab Menu Bar Pinning:** Click any lab (**Antigravity**, **Claude**, or **GPT**) in the popover to pin its logo and live percentage directly to your macOS menu bar and inspect its individual quota windows (5-hour, weekly, model pools). Your selection persists across relaunches.
- **Automatic 50% Explosion Animation:** Whenever any subscription crosses **50%**, the menu bar icon flashes into a pixel starburst, fires a floating pixel-particle burst beneath the menu bar, and triggers a multi-stage explosion + shake on that lab's card. Click **Test 50%** in the popover anytime to preview it.
- **Lightweight & Native:** Pure Swift / SwiftUI / AppKit (`LSUIElement`, no Dock icon, zero external dependencies).

## Requirements

- macOS 14.0+ (Apple Silicon)
- Xcode Command Line Tools (`xcode-select --install`)
- [T3 Code](https://github.com/pingdotgg/t3code) installed and running (to populate `~/.t3/caches/*.json`)

## Add to Your macOS Menu Bar

### 1. Clone and Build

```bash
git clone https://github.com/Malgsx/t3-usagebar.git
cd t3-usagebar
./build.sh
```

This compiles the Swift sources into a self-contained `UsageBar.app` bundle in the project root.

### 2. Launch

```bash
open UsageBar.app
```

The selected lab's logo and live quota percentage will appear in your macOS menu bar immediately.

### 3. Install & Auto-Start at Login (Optional)

1. Move `UsageBar.app` to `/Applications`:
   ```bash
   cp -R UsageBar.app /Applications/
   ```
2. Open **System Settings → General → Login Items & Extensions**.
3. Under **Open at Login**, click **`+`** and select `/Applications/UsageBar.app`.

## Project Structure

- `Sources/Models.swift` — T3 Code cache JSON models & countdown formatters
- `Sources/UsageStore.swift` — File-system watcher, per-lab selection, and 50% threshold arming/re-arming
- `Sources/PixelLogos.swift` — Official brand vector paths, color schemas, and 16×16 explosion starburst
- `Sources/ExplosionView.swift` — Multi-stage 60fps pixel explosion canvas and floating menu bar burst overlay
- `Sources/PopoverView.swift` — Sleek minimal SwiftUI popover UI
- `Sources/AppDelegate.swift` — `NSStatusBar` integration and popover anchoring
- `build.sh` — One-command `swiftc` compiler and `.app` bundler

## Credits & License

Built as a macOS menu bar companion for [**T3 Code**](https://github.com/pingdotgg/t3code) by [T3 Tools Inc.](https://github.com/pingdotgg) (MIT License).

Licensed under the [MIT License](LICENSE).
