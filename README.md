# Usage Bar

A sleek, native macOS menu bar app inspired by and built for [**T3 Code**](https://github.com/pingdotgg/t3code) that tracks your **Antigravity**, **Claude**, and **GPT / Codex** subscription quotas live, with an automatic **50% explosion animation** that plays right in your menu bar when any subscription hits halfway.

## Preview

### 50% Auto-Explosion Animation

![Usage Bar 50% explosion animation](assets/explosion-50-v4.gif)

[Download or watch the MP4 video](assets/explosion-50-v4.mp4)

### Dark and Light Mode

| Dark Mode | Light Mode |
| --- | --- |
| ![Usage Bar Dark Mode](assets/menubar-dark-v2.png) | ![Usage Bar Light Mode](assets/menubar-light-v2.png) |

## Features

- **Live Quota Tracking (Zero Extra Auth):** Reads T3 Code's local quota caches (`~/.t3/caches/antigravity.json`, `claudeAgent.json`, and `codex.json`) in real time using macOS file-system watching. No API keys or extra logins required.
- **Official Brand Logos:** Crisp official **Google Antigravity** (4-color gradient), **Claude** (`#D97757`), and **OpenAI / GPT** (adaptive monochrome) logos in both the menu bar and popover.
- **Per-Lab Menu Bar Pinning:** Click any lab (**Antigravity**, **Claude**, or **GPT**) in the popover to pin its logo and live percentage directly to your macOS menu bar and inspect its individual quota windows (5-hour, weekly, and model pools). Your selection persists across relaunches.
- **Automatic 50% Explosion Animation:** Whenever any subscription crosses **50%**, a soft shockwave ring and brand-color sparks pop out of that lab's menu bar icon and drift down, the percentage turns orange, and that lab's card in the popover plays its own explosion and shake. Click **Test 50%** in the popover anytime to preview it.
- **Lightweight and Native:** Pure Swift, SwiftUI, and AppKit (`LSUIElement`, no Dock icon, zero external dependencies).

## Requirements

- macOS 14.0 or later (Apple Silicon)
- Xcode Command Line Tools (`xcode-select --install`)
- [T3 Code](https://github.com/pingdotgg/t3code) installed and running (to populate `~/.t3/caches/*.json`)

## Steps to Add Usage Bar to Your macOS Menu Bar

Follow these steps in order:

1. **Install Xcode Command Line Tools** (skip if you already have `swiftc` installed):
   ```bash
   xcode-select --install
   ```
2. **Clone this repository:**
   ```bash
   git clone https://github.com/Malgsx/usage-bar.git
   cd usage-bar
   ```
3. **Build the macOS app bundle:**
   ```bash
   ./build.sh
   ```
   This compiles the Swift sources into a self-contained `UsageBar.app` bundle in the project folder.
4. **Move `UsageBar.app` into `/Applications`:**
   ```bash
   cp -R UsageBar.app /Applications/
   ```
5. **Launch it:**
   ```bash
   open /Applications/UsageBar.app
   ```
   Your selected lab's logo and live quota percentage will appear in the macOS menu bar right away.
6. **Start automatically at login (optional):**
   - Open **System Settings > General > Login Items & Extensions**.
   - Under **Open at Login**, click **`+`**.
   - Select `/Applications/UsageBar.app` and click **Open**.

## Project Structure

- `Sources/Models.swift`: T3 Code cache JSON models and reset countdown formatters
- `Sources/UsageStore.swift`: File-system watcher, per-lab selection, and 50% threshold arming/re-arming
- `Sources/PixelLogos.swift`: Official brand vector paths, color schemas, and 16x16 explosion starburst
- `Sources/ExplosionView.swift`: Popover card explosion canvas and the Soft Pop menu bar burst overlay
- `Sources/PopoverView.swift`: Sleek minimal SwiftUI popover UI
- `Sources/AppDelegate.swift`: `NSStatusBar` integration and popover anchoring
- `build.sh`: One-command `swiftc` compiler and `.app` bundler
- `assets/`: Screenshots (`menubar-dark-v2.png`, `menubar-light-v2.png`) and explosion animation (`explosion-50-v4.gif`, `explosion-50-v4.mp4`)

## Credits and License

Built as a macOS menu bar companion for [**T3 Code**](https://github.com/pingdotgg/t3code) by [T3 Tools Inc.](https://github.com/pingdotgg) (MIT License).

Licensed under the [MIT License](LICENSE).
