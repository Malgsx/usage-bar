import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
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
        // Single instance: if another copy (for example one started by the login
        // LaunchAgent) is already running, exit quietly. Exit code 0 tells launchd
        // not to relaunch this duplicate.
        let me = ProcessInfo.processInfo.processIdentifier
        if let bundleID = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
               .contains(where: { $0.processIdentifier != me }) {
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
            name: Notification.Name("dev.maljch.usagebar.show"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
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

    /// Idempotent: does nothing if the popover is already open. A request that arrives while
    /// the app is still launching waits (up to 2 seconds) for the menu bar to place the icon.
    private func showPopover(attempt: Int = 0) {
        guard let frame = statusItem?.button?.window?.frame, frame.height > 0 else {
            if attempt < 40 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                    self?.showPopover(attempt: attempt + 1)
                }
            }
            return
        }
        if !popover.isShown {
            togglePopover(nil)
        }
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
        let provider = store.selectedProvider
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
                button.toolTip = "\(provider.displayName) · \(usage.remainingPercent)% left (\(windowLabel))"
            } else {
                button.toolTip = "\(provider.displayName) · \(usage.remainingPercent)% left"
            }
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "\(provider.displayName) · \(store.selectedUsage?.unavailableMessage ?? "no local quota data")"
        }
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
