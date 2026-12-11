# Usage Bar

A sleek, native macOS menu bar app inspired by and built for [**T3 Code**](https://github.com/pingdotgg/t3code) that tracks your **Antigravity**, **Claude**, and **GPT / Codex** subscription quotas live, with an automatic **50% explosion animation** that plays right in your menu bar when any subscription hits halfway.

## Preview

### 50% Auto-Explosion Animation

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/explosion-50-dark.gif">
  <source media="(prefers-color-scheme: light)" srcset="assets/explosion-50-light.gif">
  <img alt="Usage Bar 50% explosion animation" src="assets/explosion-50-dark.gif">
</picture>

Watch the MP4 video: [dark](assets/explosion-50-dark.mp4) or [light](assets/explosion-50-light.mp4)

### Dark and Light Mode

| Dark Mode | Light Mode |
| --- | --- |
| ![Usage Bar Dark Mode](assets/menubar-dark-v2.png) | ![Usage Bar Light Mode](assets/menubar-light-v2.png) |

## Features

- **Multiple accounts:** Usage Bar reads account names and enabled instances from T3 Code’s local settings. Each Codex, Claude, or Antigravity account has its own quota, pin, and halfway alert. Rename accounts in T3 Code’s provider settings. Identical names include the instance ID so you can tell them apart. No login credentials are read.
- **Manual refresh** — Click the circular arrow to ask the running T3 Code server for fresh limits across accounts. Usage Bar uses the local T3 CLI in `~/.t3/bin` for a 45-second read-only session on loopback. If T3 is offline or incompatible, the app rereads the cache and reports the failed request. Background updates still use the cache.
- **Live Quota Tracking (Zero Extra Auth):** Reads T3 Code's local quota caches (`~/.t3/caches/antigravity.json`, `claudeAgent.json`, `codex.json`, and each additional instance’s JSON file) in real time using macOS FSEvents (catching both atomic renames and in-place writes, even if `~/.t3/caches` is created after launch), plus a background refresh whenever the popover opens and a 10-second fallback poll. Opening and closing the popover is instant because files are read off the main thread. No API keys or extra logins required.
- **Exact Parity With T3 Code:** Displays remaining quota (`% left`), window labels, window order, rounding, reset countdowns, and weekly-exhaustion behavior to match what T3 Code renders in its own UI.
- **Official Brand Logos:** Crisp official **Google Antigravity** (4-color gradient), **Claude** (`#D97757`), and **OpenAI / GPT** (adaptive monochrome) logos in both the menu bar and popover.
- **Per-Account Menu Bar Pinning:** Click any account (**Antigravity**, **Claude**, or **GPT**) in the popover to pin its logo and live remaining percentage directly to your macOS menu bar and inspect its individual quota windows (5-hour, weekly, and model pools). Your selection persists across relaunches.
- **Reset animation** — When T3 reports a spent reset credit and restored quota, a green sweep refills the affected bars to their new levels. A pinned account also shows a brief refill under the menu bar percentage. If the panel is closed, open it to see the refill once. Usage Bar never spends a reset credit.
- **Banked Resets (ChatGPT):** The GPT card shows how many banked resets your ChatGPT plan has and when the next one expires (for example, "2 resets banked · next expires Dec 12"). Claude and Antigravity don't report banked resets yet, so their cards leave this line out.
- **Automatic 50% Explosion Animation:** Whenever any subscription crosses halfway (**50% left** or below), a soft shockwave ring and brand-color sparks pop out of the menu bar icon and drift down, the percentage turns orange, and that lab's card in the popover plays the same pop with a quick shake and a brand-color 50% tag. Click **Test 50%** in the popover anytime to preview it.
- **Lightweight and Native:** Pure Swift, SwiftUI, and AppKit (`LSUIElement`, no Dock icon, zero external dependencies).

## Requirements

- macOS 14.0 or later (Apple Silicon or Intel)
- Xcode Command Line Tools (`xcode-select --install`). **Full Xcode is not required.** See [Building Without Xcode](#building-without-xcode).
- [T3 Code](https://github.com/pingdotgg/t3code) installed and running (to populate `~/.t3/caches/*.json`)

## Steps to Add Usage Bar to Your macOS Menu Bar

Follow these steps in order:

1. **Install Xcode Command Line Tools** (skip if you already have `swiftc` installed). You don't need the full Xcode app:
   ```bash
   xcode-select --install
   ```
2. **Clone this repository:**
   ```bash
   git clone https://github.com/Malgsx/usage-bar.git
   cd usage-bar
   ```
3. **Build, install, and keep it running:**
   ```bash
   ./install.sh
   ```
   This one command:
   - Builds `UsageBar.app` from source.
   - Copies it into `/Applications`.
   - Adds a login LaunchAgent (`~/Library/LaunchAgents/dev.maljch.usagebar.plist`), so Usage Bar starts every time you log in and relaunches within about 10 seconds if it ever crashes or is closed by the system.
   - Installs the `usagebar` terminal command (into `/opt/homebrew/bin`, `/usr/local/bin` or `~/.local/bin`, whichever is writable first).
   - Launches it. Your selected lab's logo and live quota percentage appear in the macOS menu bar right away.
4. **Open it from the terminal anytime:**
   ```bash
   usagebar
   ```
   This starts Usage Bar if it isn't running and pops the popover open. It also works over SSH or from an AI coding agent, and the app keeps running after that session closes because it is started through launchd. Other commands:

   | Command | What it does |
   | --- | --- |
   | `usagebar` | Start it if needed and open the popover |
   | `usagebar status` | Show whether it is running |
   | `usagebar restart` | Restart it |
   | `usagebar quit` | Quit it |
   | `usagebar help` | List the commands |

   Clicking **Quit** in the popover (or `usagebar quit`) quits Usage Bar for real, and it won't relaunch on its own until your next login. Run `usagebar` to bring it back.
5. **Updating:** pull the latest code and run the installer again:
   ```bash
   git pull origin main
   ./install.sh
   ```
6. **Uninstalling:** remove the LaunchAgent, the `usagebar` command and the app with:
   ```bash
   ./install.sh --uninstall
   ```

### Manual Install (Without the LaunchAgent)

Prefer to manage it yourself? Follow these steps in order instead of step 3:

1. **Build the app bundle:**
   ```bash
   ./build.sh
   ```
2. **Move it into `/Applications`:**
   ```bash
   cp -R UsageBar.app /Applications/
   ```
3. **Launch it:**
   ```bash
   open /Applications/UsageBar.app
   ```
4. **Start automatically at login (optional):**
   - Open **System Settings > General > Login Items & Extensions**.
   - Under **Open at Login**, click **`+`**.
   - Select `/Applications/UsageBar.app` and click **Open**.

   A login item starts Usage Bar at login but does not relaunch it if it stops, which is why `./install.sh` is recommended.

## Building Without Xcode

Usage Bar builds with only the free Xcode Command Line Tools. Builds are tested against a Command Line Tools-only toolchain (`xcode-select -p` prints `/Library/Developer/CommandLineTools` when that is all you have).

If the build fails with `external macro implementation type 'SwiftUIMacros.StateMacro' could not be found`, you are building an older copy that used SwiftUI macros, whose plugin only ships with full Xcode. Follow these steps in order:

1. **Update to the latest code:**
   ```bash
   git pull origin main
   ```
2. **Build again:**
   ```bash
   ./build.sh
   ```
3. **Still failing?** [Open an issue](https://github.com/Malgsx/usage-bar/issues) with the error output.

**Note for contributors:** to keep Command Line Tools builds working, avoid SwiftUI macros such as `@State`, `@Entry` and `#Preview`. Use `ObservableObject` with `@StateObject` or `@ObservedObject` instead. On a Mac that also has Xcode, test a Command Line Tools-only build with:
```bash
DEVELOPER_DIR=/Library/Developer/CommandLineTools ./build.sh
```

## Troubleshooting: A Card Says It Has No Quota

Usage Bar shows what T3 Code has cached, with one intentional exception for Antigravity (below). When T3 Code can't read a lab's limits, the card shows T3 Code's reason in place of the percentage.

**"Sign in with Google to see Antigravity limits."** T3 Code reads Antigravity quota with a token file it expects the Antigravity CLI (`agy`) to save. On some Macs, `agy` keeps its Google login in the macOS keychain instead, so T3 Code can't read quota there even though chat works.

Usage Bar handles this for you, and this is the only case where it reads quota from somewhere other than T3 Code's cache: when T3 Code has no Antigravity quota, Usage Bar runs `agy usage --json` itself on T3 Code's cadence (every 5 minutes, retrying after 30 seconds on failure, or when you click Refresh with a 15-second cooldown) and shows those numbers instead. If `agy` fails briefly, the last good numbers stay; if it reports that you are signed out, the card goes back to T3 Code's message. Usage Bar looks for `agy` in `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`, `Antigravity.app`, and `PATH`. You can check that it works with:
```bash
agy usage --json
```
If that prints `"status": "SUCCESS"`, the Antigravity card fills in within a few seconds. If it asks you to sign in, sign in to Antigravity (in T3 Code or with `agy`) and try again.

**"Allow usage access to show this agent's limits."** Open T3 Code's Usage view and allow usage access for that provider so T3 Code can populate its cache.

**"Update Antigravity to 1.5.22 or newer to see limits."** Update the Antigravity CLI, then refresh the provider in T3 Code.

## Project Structure

- `Sources/Models.swift`: T3 Code cache JSON models, remaining-percent rounding, window sorting, weekly-exhaustion rules, and reset countdown formatters
- `Sources/AgyUsageFallback.swift`: Reads Antigravity quota from `agy usage --json` when T3 Code's cache has none
- `Sources/UsageStore.swift`: FSEvents cache watcher, background cache loading, fallback poll, per-account selection, and 50% threshold arming/re-arming
- `Sources/PixelLogos.swift`: Official brand vector paths and colors for the menu bar icon and popover logos
- `Sources/ExplosionView.swift`: Soft Pop burst for the popover cards and the menu bar overlay
- `Sources/PopoverView.swift`: Sleek minimal SwiftUI popover UI
- `Sources/AppDelegate.swift`: `NSStatusBar` integration, popover anchoring, and `usagebar://show` handling
- `Sources/main.swift`: App entry point
- `build.sh`: One-command `swiftc` compiler and `.app` bundler
- `install.sh`: Builds, installs to `/Applications`, registers the keep-alive login LaunchAgent and installs the `usagebar` command (`--uninstall` to remove)
- `bin/usagebar`: Command-line launcher (`usagebar`, `status`, `restart`, `quit`)
- `assets/`: Screenshots (`menubar-dark-v2.png`, `menubar-light-v2.png`) and explosion animation (`explosion-50-dark.gif`, `explosion-50-light.gif`, and matching MP4s)

## Credits and License

Built as a macOS menu bar companion for [**T3 Code**](https://github.com/pingdotgg/t3code) by [T3 Tools Inc.](https://github.com/pingdotgg) (MIT License).

Licensed under the [MIT License](LICENSE).
