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
    /// True while the orange starburst flash is showing in the menu bar
    private var isExploding = false

    func applicationDidFinishLaunching(_ notification: Notification) {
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
    }

    /// Shows the selected lab's pixel logo + live percentage (or the starburst while exploding)
    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let provider = store.selectedProvider
        button.image = makeMenuBarPixelIcon(provider: provider, exploding: isExploding)

        if let usage = store.selectedUsage, usage.isAvailable {
            let text = " \(usage.roundedPercent)%"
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
            button.toolTip = "\(provider.displayName) · \(usage.roundedPercent)% used"
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "\(provider.displayName) · no local quota data"
        }
    }

    private func playMenuBarExplosion(provider: ProviderID, percent: Int) {
        iconResetWorkItem?.cancel()
        isExploding = true
        updateStatusButton()

        // Fire floating pixel burst right below the menu bar icon
        overlay.burst(under: statusItem.button, providerName: provider.displayName, percent: percent)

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
