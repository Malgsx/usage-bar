import SwiftUI
import AppKit

/// "Soft Pop": one fading shockwave ring plus round brand-color sparks that drift down with
/// gravity. Particles are deterministic, so every burst plays the same way.
struct SoftPop {
    struct Spark {
        let vx: Double
        let vy: Double
        let radius: Double
        let colorIndex: Int
        let life: Double
    }

    let sparks: [Spark]
    let ringReach: Double

    /// Stable pseudo-random value in 0..<1
    private static func rnd(_ i: Int, _ salt: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
        return v - floor(v)
    }

    /// Popover card: sparks in every direction
    static let card = SoftPop(sparks: (0..<34).map { i in
        let angle = rnd(i, 11) * .pi * 2
        let speed = 60.0 + rnd(i, 12) * 150.0
        return Spark(vx: cos(angle) * speed, vy: sin(angle) * speed * 0.7,
                     radius: 1.6 + rnd(i, 13) * 1.9, colorIndex: Int(rnd(i, 14) * 4) % 4, life: 1.2 + rnd(i, 15) * 0.8)
    }, ringReach: 90)

    /// Menu bar icon: sparks fall downward only, away from the top of the screen
    static let menuBar = SoftPop(sparks: (0..<38).map { i in
        let angle = 0.06 + rnd(i, 1) * (.pi - 0.12)
        let speed = 75.0 + rnd(i, 2) * 170.0
        return Spark(vx: cos(angle) * speed, vy: sin(angle) * speed * 0.8,
                     radius: 1.6 + rnd(i, 3) * 1.9, colorIndex: Int(rnd(i, 4) * 4) % 4, life: 1.3 + rnd(i, 5) * 0.8)
    }, ringReach: 64)

    func draw(_ ctx: GraphicsContext, center: CGPoint, t: Double, palette: [Color]) {
        guard t >= 0, !palette.isEmpty else { return }
        if t < 0.7 {
            let k = 1 - pow(1 - t / 0.7, 3)
            let r = 8 + ringReach * k
            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                       with: .color(palette[0].opacity(0.75 * (1 - k))), lineWidth: 2 * (1 - k) + 0.6)
        }
        let drag = (1 - exp(-1.6 * t)) / 1.6
        for s in sparks where t < s.life {
            let k = t / s.life
            let x = center.x + s.vx * drag
            let y = center.y + s.vy * drag + 70 * t * t
            let r = s.radius * (1 - 0.4 * k)
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .color(palette[s.colorIndex % palette.count].opacity(1 - k * k)))
        }
    }
}

/// Soft Pop over a popover card plus a bounce-in brand-color alert pill.
struct ExplosionCanvasView: View {
    let triggerDate: Date?
    let label: String
    let duration: Double
    let palette: [Color]

    /// Snappy bounce-in: overshoots to ~1.17x then settles at 1.0
    private static func pillScale(_ t: Double) -> Double {
        let u = min(1.0, max(0.0, (t - 0.06) / 0.34))
        return max(0.0, 1.0 - pow(2.0, -9.0 * u) * cos(u * 11.0))
    }

    private static func pillOpacity(_ t: Double, duration: Double) -> Double {
        let start = 0.06
        if t < start { return 0 }
        let fadeIn = min(1.0, (t - start) / 0.06)
        let fadeOutStart = duration * 0.72
        let fadeOut = t > fadeOutStart ? max(0.0, (duration - t) / (duration - fadeOutStart)) : 1.0
        return fadeIn * fadeOut
    }

    var body: some View {
        if let start = triggerDate {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSince(start)
                if elapsed >= 0 && elapsed < duration {
                    ZStack {
                        Canvas { context, size in
                            SoftPop.card.draw(context, center: CGPoint(x: size.width / 2, y: size.height / 2),
                                              t: elapsed, palette: palette)
                        }

                        Text(label)
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.first ?? .orange)
                            )
                            .scaleEffect(Self.pillScale(elapsed))
                            .opacity(Self.pillOpacity(elapsed, duration: duration))
                    }
                    .allowsHitTesting(false)
                }
            }
        }
    }
}

/// Soft Pop played right on the menu bar icon when a lab reaches 50% left
struct SoftPopBurstView: View {
    let triggerDate: Date
    let origin: CGPoint          // icon center in view coordinates (top-left origin)
    let palette: [Color]
    var duration: Double = 2.2

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSince(triggerDate)
            Canvas { ctx, _ in
                guard t < duration else { return }
                SoftPop.menuBar.draw(ctx, center: origin, t: t, palette: palette)
            }
        }
        .allowsHitTesting(false)
    }
}

extension ProviderID {
    /// Spark colors for the Soft Pop bursts (first color also tints the ring and the pill)
    var burstPalette: [Color] {
        func hex(_ v: UInt32) -> Color {
            Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
        }
        switch self {
        case .antigravity: return [hex(0x4285F4), hex(0xEA4335), hex(0xFBBC04), hex(0x34A853)]
        case .claude:      return [hex(0xD97757), hex(0xE8916F), hex(0xF2B39A), hex(0xB85A3B)]
        case .gpt:         return [hex(0x10A37F), hex(0x0B7A5E), hex(0x34C79F), hex(0x6B7280)]
        case .cursor:      return [hex(0x38BDF8), hex(0x818CF8), hex(0x94A3B8), hex(0x0EA5E9)]
        case .other:       return [hex(0x6366F1), hex(0x8B5CF6), hex(0x38BDF8), hex(0x64748B)]
        }
    }
}

/// Floating transparent click-through window that plays the Soft Pop burst on top of the menu bar icon
@MainActor
final class MenuBarExplosionOverlay {
    private var window: NSWindow?
    private var hideWorkItem: DispatchWorkItem?

    func burst(under button: NSStatusBarButton?, provider: ProviderID) {
        hideWorkItem?.cancel()
        window?.orderOut(nil)

        let panelSize = NSSize(width: 260, height: 200)
        var iconCenter = NSPoint(x: 400, y: 600)   // screen coordinates

        if let button, let btnWindow = button.window {
            // Center on the logo image, not the whole button (the percentage sits to its right)
            var imageRect = button.bounds
            if let cell = button.cell as? NSButtonCell, button.image != nil {
                imageRect = cell.imageRect(forBounds: button.bounds)
            }
            let inWindow = button.convert(imageRect, to: nil)
            let onScreen = btnWindow.convertToScreen(inWindow)
            iconCenter = NSPoint(x: onScreen.midX, y: onScreen.midY)
        } else if let screen = NSScreen.main {
            iconCenter = NSPoint(x: screen.frame.maxX - 160, y: screen.frame.maxY - 12)
        }

        // Window top edge sits at the top of the screen, so the ring can sweep over the menu bar
        let screenTop = NSScreen.screens.first(where: { $0.frame.contains(iconCenter) })?.frame.maxY ?? (iconCenter.y + 12)
        let origin = NSPoint(x: iconCenter.x - panelSize.width / 2, y: screenTop - panelSize.height)
        let local = CGPoint(x: panelSize.width / 2, y: screenTop - iconCenter.y)

        let win = NSWindow(contentRect: NSRect(origin: origin, size: panelSize), styleMask: [.borderless], backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = false
        win.level = .popUpMenu
        win.ignoresMouseEvents = true
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let duration = 2.2
        let rootView = SoftPopBurstView(triggerDate: Date(), origin: local, palette: provider.burstPalette, duration: duration)
            .frame(width: panelSize.width, height: panelSize.height)

        win.contentView = NSHostingView(rootView: rootView)
        win.orderFrontRegardless()
        self.window = win

        let work = DispatchWorkItem { [weak self] in
            self?.window?.orderOut(nil)
            self?.window = nil
        }
        self.hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.1, execute: work)
    }
}
