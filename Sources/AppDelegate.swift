import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let store = UsageStore()
    private let overlay = MenuBarExplosionOverlay()
    private var cancellables = Set<AnyCancellable>()
    private var iconResetWorkItem: DispatchWorkItem?
    private var menuIcons: [ProviderID: NSImage] = [:]
    /// True while the Soft Pop burst is playing on the menu bar icon
    private var isExploding = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Single instance: the oldest copy wins. A newer duplicate (for example one that
        // LaunchServices started for a usagebar:// link while the LaunchAgent copy was
        // still launching) hands the show request to the original and exits. Exit code 0
        // tells launchd not to relaunch it.
        let me = NSRunningApplication.current
        if let bundleID = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
               .contains(where: { $0.processIdentifier != me.processIdentifier && Self.isOlder($0, than: me) }) {
            DistributedNotificationCenter.default().postNotificationName(
                Self.showNotification, object: nil, userInfo: nil, deliverImmediately: true)
            exit(0)
        }

        // A menu bar app has no windows, so make sure macOS never treats it as
        // idle and closes it on its own.
        ProcessInfo.processInfo.disableAutomaticTermination("Usage Bar lives in the menu bar")
        ProcessInfo.processInfo.disableSuddenTermination()

        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.imageHugsTitle = true
            button.target = self
            button.action = #selector(togglePopover(_:))
        }

        let pop = NSPopover()
        pop.delegate = self
        pop.behavior = .transient
        pop.animates = false
        let hosting = NSHostingController(
            rootView: PopoverView(store: store, onQuit: {
                NSApp.terminate(nil)
            })
        )
        hosting.sizingOptions = .preferredContentSize
        pop.contentViewController = hosting
        popover = pop
        // Build and lay out the SwiftUI view once now, offscreen, so the first open is warm
        hosting.view.layoutSubtreeIfNeeded()

        store.onPinnedRefill = { [weak self] before, after in
            self?.playMenuBarRefill(from: before, to: after)
        }

        store.onThresholdExplosion = { [weak self] provider in
            self?.playMenuBarExplosion(provider: provider)
        }

        // @Published emits in willSet, so hop to the next main-queue turn to read settled values
        store.$providers
            .combineLatest(store.$simulation, store.$selectedProvider)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _ in
                self?.updateStatusButton()
            }
            .store(in: &cancellables)

        // `usagebar` CLI fallback when `open usagebar://show` fails
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleShowRequest(_:)),
            name: Self.showNotification,
            object: nil,
            suspensionBehavior: .deliverImmediately
        )

        // A cold `usagebar` leaves this marker instead of racing the launch with `open`
        if Self.consumeShowOnLaunchMarker() {
            showPopoverWhenSettled()
        }
    }

    private static let showNotification = Notification.Name("dev.maljch.usagebar.show")

    private static func isOlder(_ a: NSRunningApplication, than b: NSRunningApplication) -> Bool {
        switch (a.launchDate, b.launchDate) {
        case let (da?, db?) where da != db: return da < db
        default: return a.processIdentifier < b.processIdentifier
        }
    }

    /// `~/Library/Caches/dev.maljch.usagebar/show-on-launch`, written by `usagebar` just before a
    /// cold start. Honored only if fresh, so a stale marker never pops the popover at login.
    private static func consumeShowOnLaunchMarker() -> Bool {
        let fm = FileManager.default
        let url = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/dev.maljch.usagebar/show-on-launch")
        guard let modified = (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        else { return false }
        try? fm.removeItem(at: url)
        return Date().timeIntervalSince(modified) < 15
    }

    @objc private func handleShowRequest(_ note: Notification) {
        showPopover()
    }

    /// `usagebar://show` (sent by the `usagebar` CLI through `open`). Works even when the
    /// CLI runs outside the desktop session, where distributed notifications don't arrive.
    func application(_ application: NSApplication, open urls: [URL]) {
        if urls.contains(where: { $0.scheme == "usagebar" }) {
            showPopover()
        }
    }

    /// Idempotent: does nothing if the popover is already open. While the app is still
    /// launching, waits (up to 2 seconds) for the menu bar to place the icon.
    private func showPopover(attempt: Int = 0) {
        if !statusItemIsPlaced() && attempt < 40 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.showPopover(attempt: attempt + 1)
            }
            return
        }
        if !popover.isShown && statusItem?.button?.window != nil {
            togglePopover(nil)
        }
    }

    /// Cold start from `usagebar`: open once the icon has its final width and position.
    /// Opening earlier anchors the popover to an icon that is still moving (the title
    /// appears once usage loads, and the Antigravity fallback can take a few seconds),
    /// which on a crowded or notched menu bar detaches the popover or closes it.
    private func showPopoverWhenSettled(attempt: Int = 0, lastFrame: NSRect = .zero) {
        let frame = statusItem?.button?.window?.frame ?? .zero
        let selected = store.providers.first { $0.id == store.selectedProvider }
        let hasReading = store.lastUpdated != nil && (selected?.windows.isEmpty == false || attempt >= 40)
        if (hasReading && statusItemIsPlaced() && frame == lastFrame) || attempt >= 60 {
            showPopover()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.showPopoverWhenSettled(attempt: attempt + 1, lastFrame: frame)
        }
    }

    /// The status item's window is on screen, visible, and sitting in the menu bar.
    private func statusItemIsPlaced() -> Bool {
        guard let window = statusItem?.button?.window, let screen = window.screen,
              window.frame.height > 0, window.occlusionState.contains(.visible)
        else { return false }
        return window.frame.maxY >= screen.frame.maxY - 1
            && screen.frame.contains(NSPoint(x: window.frame.midX, y: window.frame.midY))
    }

    private func menuIcon(for provider: ProviderID) -> NSImage {
        if let cached = menuIcons[provider] { return cached }
        let icon = makeMenuBarIcon(provider: provider)
        menuIcons[provider] = icon
        return icon
    }

    /// Shows the selected lab's logo + live remaining percentage (matches T3 Code's UI;
    /// number turns orange while the burst plays or at <= 50% left)
    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let provider = store.selectedUsage?.provider ?? .antigravity
        let name = store.selectedUsage?.account.displayName ?? provider.displayName
        let icon = menuIcon(for: provider)
        if button.image !== icon {
            button.image = icon
        }

        if let usage = store.selectedUsage, usage.isAvailable {
            let text = " \(usage.remainingPercent)%"
            let color: NSColor
            if isExploding {
                color = .systemOrange
            } else if usage.isCritical {
                color = .systemRed
            } else if usage.isHalfwayOrMore {
                color = .systemOrange
            } else {
                color = .labelColor
            }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: color,
                .baselineOffset: 0.5
            ]
            button.attributedTitle = NSAttributedString(string: text, attributes: attrs)
            if let windowLabel = usage.primaryWindow?.label {
                button.toolTip = "\(name) · \(usage.remainingPercent)% left (\(windowLabel))"
            } else {
                button.toolTip = "\(name) · \(usage.remainingPercent)% left"
            }
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "\(name) · \(store.selectedUsage?.unavailableMessage ?? "no local quota data")"
        }
    }

    func popoverDidClose(_ notification: Notification) {
        store.popoverDidClose()
    }

    private func playMenuBarRefill(from before: Double, to after: Double) {
        guard let button = statusItem.button else { return }
        updateStatusButton()
        button.wantsLayer = true
        let line = CAShapeLayer()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 3, y: button.bounds.height - 2))
        path.addLine(to: CGPoint(x: button.bounds.width - 3, y: button.bounds.height - 2))
        line.path = path
        line.strokeColor = NSColor.systemGreen.cgColor
        line.lineWidth = 2.5
        line.lineCap = .round
        line.strokeEnd = CGFloat(after / 100)
        button.layer?.addSublayer(line)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let fill = CABasicAnimation(keyPath: "strokeEnd")
            fill.fromValue = before / 100
            fill.toValue = after / 100
            fill.duration = 1.1
            fill.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            line.add(fill, forKey: "refill")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { line.removeFromSuperlayer() }
    }

    private func playMenuBarExplosion(provider: ProviderID) {
        iconResetWorkItem?.cancel()
        isExploding = true
        updateStatusButton()

        // Soft Pop: brand-color sparks and a shockwave ring centered on the menu bar icon
        overlay.burst(under: statusItem.button, provider: provider)

        let reset = DispatchWorkItem { [weak self] in
            self?.isExploding = false
            self?.updateStatusButton()
        }
        iconResetWorkItem = reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: reset)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            store.popoverWillOpen()
            // NSStatusBarButton is flipped, so .maxY anchors cleanly below the menu bar
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate()
        }
    }
}
