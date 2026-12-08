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
            button.image = makeMenuBarPixelIcon(provider: store.selectedProvider, exploding: false)
            button.imagePosition = .imageLeading
            button.imageHugsTitle = true
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        }

        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.delegate = self
        let hosting = NSHostingController(
            rootView: PopoverView(store: store, onQuit: {
                NSApp.terminate(nil)
            })
        )
        hosting.sizingOptions = .preferredContentSize
        pop.contentViewController = hosting
        self.popover = pop

        store.onThresholdExplosion = { [weak self] provider, percent in
            self?.playMenuBarExplosion(provider: provider, percent: percent)
        }

        // @Published emits in willSet, so hop to the next main-queue turn to read settled values
        store.$providers
            .combineLatest(store.$simulatedProvider, store.$simulatedPercent, store.$selectedProvider)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _, _ in
                self?.updateStatusButton()
            }
            .store(in: &cancellables)

        updateStatusButton()

        // `usagebar` CLI: posts this distributed notification to pop the popover open
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleShowRequest(_:)),
            name: Notification.Name("dev.maljch.usagebar.show"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    func popoverWillShow(_ notification: Notification) {
        store.reload()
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

    private func showPopover() {
        if !popover.isShown {
            togglePopover(nil)
        } else {
            store.reload()
        }
    }

    /// Shows the selected lab's logo + live remaining percentage (matches T3 Code's UI;
    /// number turns orange while the burst plays or at <= 50% left)
    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let provider = store.selectedProvider
        button.image = makeMenuBarPixelIcon(provider: provider, exploding: false)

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

    private func playMenuBarExplosion(provider: ProviderID, percent: Int) {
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
            store.reload()
            // NSStatusBarButton is flipped, so .maxY anchors cleanly below the menu bar
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
