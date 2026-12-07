import SwiftUI
import AppKit

/// Multi-stage pixel blast triggered when usage hits 50%:
/// white-hot core flash → 8-axis pixel rays → double shockwave rings → fast trailing sparks
/// → flickering ember chunks → drifting smoke squares → bounce-in alert pill.
struct ExplosionCanvasView: View {
    let triggerDate: Date?
    var label: String = "50% REACHED"
    var duration: Double = 1.6
    /// When set, plays the Soft Pop style (shockwave ring + round brand-color sparks) instead of the pixel blast
    var palette: [Color]? = nil

    // MARK: Palette

    private static let hotWhite = Color.white
    private static let hotYellow = Color(red: 1.0, green: 0.90, blue: 0.42)
    private static let amber = Color(red: 1.0, green: 0.72, blue: 0.18)
    private static let emberOrange = Color(red: 1.0, green: 0.42, blue: 0.16)
    private static let emberRed = Color(red: 0.98, green: 0.24, blue: 0.24)
    private static let smokeGray = Color(white: 0.56)
    private static let pillFill = Color(red: 0.96, green: 0.32, blue: 0.14)
    private static let pillBorder = Color(red: 0.09, green: 0.07, blue: 0.06)

    // MARK: Deterministic particles (same crisp blast every time)

    private struct Spark {
        let angle: Double
        let speed: Double
        let color: Color
    }

    private struct Ember {
        let angle: Double
        let speed: Double
        let gravity: Double
        let size: CGFloat
        let phase: Double
    }

    private struct Smoke {
        let originX: Double
        let originY: Double
        let rise: Double
        let sway: Double
        let delay: Double
        let phase: Double
    }

    /// Stable pseudo-random value in 0..<1
    private static func rnd(_ i: Int, _ salt: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
        return v - floor(v)
    }

    private static let sparks: [Spark] = {
        let count = 22
        return (0..<count).map { i in
            let base = (Double(i) / Double(count)) * (.pi * 2.0)
            return Spark(
                angle: base + (rnd(i, 1) - 0.5) * 0.34,
                speed: 170.0 + rnd(i, 2) * 180.0,
                color: (i % 3 == 0) ? hotWhite : hotYellow
            )
        }
    }()

    private static let embers: [Ember] = {
        let count = 16
        return (0..<count).map { i in
            let base = (Double(i) / Double(count)) * (.pi * 2.0)
            return Ember(
                angle: base + (rnd(i, 3) - 0.5) * 0.5,
                speed: 60.0 + rnd(i, 4) * 95.0,
                gravity: 70.0 + rnd(i, 5) * 80.0,
                size: CGFloat(4 + (i % 3)),
                phase: rnd(i, 6) * 6.28
            )
        }
    }()

    private static let smokes: [Smoke] = {
        (0..<9).map { i in
            Smoke(
                originX: (rnd(i, 7) - 0.5) * 60.0,
                originY: (rnd(i, 8) - 0.5) * 22.0,
                rise: 14.0 + rnd(i, 9) * 18.0,
                sway: 4.0 + rnd(i, 10) * 6.0,
                delay: 0.20 + rnd(i, 11) * 0.28,
                phase: rnd(i, 12) * 6.28
            )
        }
    }()

    // MARK: Drawing

    /// Fills one hard-edged square pixel centred on (x, y), snapped to whole points
    private static func square(_ ctx: GraphicsContext, x: CGFloat, y: CGFloat, side: CGFloat, color: Color) {
        let rect = CGRect(
            x: (x - side / 2).rounded(),
            y: (y - side / 2).rounded(),
            width: side,
            height: side
        )
        ctx.fill(Path(rect), with: .color(color))
    }

    private static func drawSmoke(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, t: Double, duration: Double) {
        for s in smokes {
            let age = t - s.delay
            let life = duration - s.delay
            guard age > 0, life > 0 else { continue }
            let f = min(1.0, age / life)
            let fadeIn = min(1.0, f / 0.18)
            let alpha = 0.30 * fadeIn * (1.0 - f)
            let x = cx + CGFloat(s.originX + sin(age * 2.4 + s.phase) * s.sway)
            let y = cy + CGFloat(s.originY - s.rise * age)
            let side = CGFloat(5.0 + f * 6.0).rounded()
            square(ctx, x: x, y: y, side: side, color: smokeGray.opacity(alpha))
        }
    }

    private static func drawRings(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, maxRadius: CGFloat, t: Double) {
        for ring in 0..<2 {
            let age = t - Double(ring) * 0.14
            let life = 0.70
            guard age > 0, age < life else { continue }
            let f = age / life
            let eased = 1.0 - pow(1.0 - f, 3.0)
            let reach: CGFloat = (ring == 0) ? 1.0 : 0.68
            let radius = 8.0 + CGFloat(eased) * maxRadius * reach
            let side: CGFloat = (ring == 0) ? 3 : 2
            let color = ((ring == 0) ? amber : emberOrange).opacity(0.9 * (1.0 - f))
            // Ring built from square pixels snapped to a 3pt lattice around the centre
            let count = max(14, Int((2.0 * .pi * radius) / 7.0))
            for i in 0..<count {
                let a = (Double(i) / Double(count)) * (.pi * 2.0)
                let dx = (cos(a) * Double(radius) / 3.0).rounded() * 3.0
                let dy = (sin(a) * Double(radius) / 3.0).rounded() * 3.0
                square(ctx, x: cx + CGFloat(dx), y: cy + CGFloat(dy), side: side, color: color)
            }
        }
    }

    private static func drawRays(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, maxRadius: CGFloat, t: Double) {
        let life = 0.50
        guard t < life else { return }
        let f = t / life
        let eased = 1.0 - pow(1.0 - f, 3.0)
        for axis in 0..<8 {
            let a = Double(axis) * (.pi / 4.0)
            let isDiagonal = axis % 2 == 1
            let reach = Double(maxRadius) * (isDiagonal ? 0.78 : 1.0)
            let head = 10.0 + eased * reach
            for k in 0..<5 {
                let d = head - Double(k) * 6.0
                guard d > 7.0 else { continue }
                let alpha = (1.0 - f) * (1.0 - Double(k) * 0.19)
                let color: Color = (k == 0) ? hotWhite : ((k < 3) ? hotYellow : amber)
                let side: CGFloat = (k < 2) ? 4 : 3
                square(ctx, x: cx + CGFloat(cos(a) * d), y: cy + CGFloat(sin(a) * d), side: side, color: color.opacity(alpha))
            }
        }
    }

    private static func drawEmbers(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, t: Double, duration: Double) {
        let age = t - 0.03
        guard age > 0 else { return }
        let f = min(1.0, age / (duration - 0.03))
        let fade = max(0.0, 1.0 - pow(f, 1.6))
        for e in embers {
            let drag = (1.0 - exp(-2.6 * age)) / 2.6
            let dx = cos(e.angle) * e.speed * drag
            let dy = sin(e.angle) * e.speed * drag + 0.5 * e.gravity * age * age
            // Hard two-state flicker keeps the chunks looking like pixels, not glows
            let lit = sin(age * 38.0 + e.phase) > 0
            let color = lit ? emberOrange : emberRed
            let alpha = fade * (lit ? 1.0 : 0.6)
            square(ctx, x: cx + CGFloat(dx), y: cy + CGFloat(dy), side: e.size, color: color.opacity(alpha))
        }
    }

    private static func drawSparks(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, t: Double) {
        let life = 0.75
        guard t < life else { return }
        let f = t / life
        let fade = 1.0 - pow(f, 1.5)
        for s in sparks {
            // Head pixel plus three trailing pixels sampled slightly back in time
            for k in 0..<4 {
                let tk = t - Double(k) * 0.022
                guard tk > 0 else { continue }
                let drag = (1.0 - exp(-4.2 * tk)) / 4.2
                let dx = cos(s.angle) * s.speed * drag
                let dy = sin(s.angle) * s.speed * drag + 15.0 * tk * tk
                let alpha = fade * (1.0 - Double(k) * 0.24)
                let side: CGFloat = (k == 0) ? 3 : 2
                square(ctx, x: cx + CGFloat(dx), y: cy + CGFloat(dy), side: side, color: s.color.opacity(alpha))
            }
        }
    }

    private static func drawCore(_ ctx: GraphicsContext, cx: CGFloat, cy: CGFloat, t: Double) {
        let life = 0.26
        guard t < life else { return }
        let f = t / life
        let fade = 1.0 - f
        let outer = (10.0 + CGFloat(f) * 30.0).rounded()
        square(ctx, x: cx, y: cy, side: outer, color: emberOrange.opacity(0.55 * fade))
        square(ctx, x: cx, y: cy, side: (outer * 0.66).rounded(), color: hotYellow.opacity(0.85 * fade))
        square(ctx, x: cx, y: cy, side: (outer * 0.36).rounded(), color: hotWhite.opacity(fade))
        // Blocky cross flare through the core
        let arm = (outer * 1.9).rounded()
        let horizontal = CGRect(x: (cx - arm / 2).rounded(), y: (cy - 2).rounded(), width: arm, height: 4)
        let vertical = CGRect(x: (cx - 2).rounded(), y: (cy - arm / 2).rounded(), width: 4, height: arm)
        ctx.fill(Path(horizontal), with: .color(hotWhite.opacity(0.9 * fade)))
        ctx.fill(Path(vertical), with: .color(hotWhite.opacity(0.9 * fade)))
    }

    private static func draw(_ ctx: GraphicsContext, size: CGSize, t: Double, duration: Double) {
        let cx = size.width / 2
        let cy = size.height / 2
        let shortSide = min(size.width, size.height)
        let longSide = max(size.width, size.height)
        // Wide, short cards still get a blast that sweeps sideways across the row
        let maxRadius = max(shortSide * 0.72, min(longSide * 0.32, 96))

        drawSmoke(ctx, cx: cx, cy: cy, t: t, duration: duration)
        drawRings(ctx, cx: cx, cy: cy, maxRadius: maxRadius, t: t)
        drawRays(ctx, cx: cx, cy: cy, maxRadius: maxRadius, t: t)
        drawEmbers(ctx, cx: cx, cy: cy, t: t, duration: duration)
        drawSparks(ctx, cx: cx, cy: cy, t: t)
        drawCore(ctx, cx: cx, cy: cy, t: t)
    }

    // MARK: Soft Pop (card)

    private static let popSparks: [(vx: Double, vy: Double, r: Double, ci: Int, life: Double)] = (0..<34).map { i in
        let a = rnd(i, 11) * .pi * 2
        let sp = 60.0 + rnd(i, 12) * 150.0
        return (cos(a) * sp, sin(a) * sp * 0.7, 1.6 + rnd(i, 13) * 1.9, Int(rnd(i, 14) * 4) % 4, 1.2 + rnd(i, 15) * 0.8)
    }

    private static func drawSoftPop(_ ctx: GraphicsContext, size: CGSize, t: Double, palette: [Color]) {
        guard !palette.isEmpty else { return }
        let cx = size.width / 2, cy = size.height / 2
        if t < 0.7 {
            let k = 1 - pow(1 - t / 0.7, 3)
            let r = 8 + 90 * k
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                       with: .color(palette[0].opacity(0.75 * (1 - k))), lineWidth: 2 * (1 - k) + 0.6)
        }
        for p in popSparks where t < p.life {
            let k = t / p.life
            let drag = (1 - exp(-1.6 * t)) / 1.6
            let x = cx + p.vx * drag, y = cy + p.vy * drag + 70 * t * t
            let r = p.r * (1 - 0.4 * k)
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .color(palette[p.ci % palette.count].opacity(1 - k * k)))
        }
    }

    // MARK: Alert pill timing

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
                            if let palette {
                                Self.drawSoftPop(context, size: size, t: elapsed, palette: palette)
                            } else {
                                Self.draw(context, size: size, t: elapsed, duration: duration)
                            }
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
                                    .fill(palette?.first ?? Self.pillFill)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(Self.pillBorder, lineWidth: palette == nil ? 1.5 : 0)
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

/// "Soft Pop" burst played right on the menu bar icon when a lab crosses 50%:
/// one fading shockwave ring plus round brand-color sparks that drift down with gravity.
struct SoftPopBurstView: View {
    let triggerDate: Date
    let origin: CGPoint          // icon center in view coordinates (top-left origin)
    let palette: [Color]
    var duration: Double = 2.2

    private struct Spark { let vx: Double; let vy: Double; let radius: Double; let colorIndex: Int; let life: Double }

    private static func rnd(_ i: Int, _ salt: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
        return v - floor(v)
    }

    private static let sparks: [Spark] = (0..<38).map { i in
        let angle = 0.06 + rnd(i, 1) * (.pi - 0.12)          // downward half only
        let speed = 75.0 + rnd(i, 2) * 170.0
        return Spark(vx: cos(angle) * speed, vy: sin(angle) * speed * 0.8,
                     radius: 1.6 + rnd(i, 3) * 1.9, colorIndex: Int(rnd(i, 4) * 4) % 4, life: 1.3 + rnd(i, 5) * 0.8)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSince(triggerDate)
            Canvas { ctx, _ in
                guard t >= 0, t < duration, !palette.isEmpty else { return }
                if t < 0.7 {
                    let k = 1 - pow(1 - t / 0.7, 3)
                    let r = 8 + 64 * k
                    let ring = Path(ellipseIn: CGRect(x: origin.x - r, y: origin.y - r, width: r * 2, height: r * 2))
                    ctx.stroke(ring, with: .color(palette[0].opacity(0.75 * (1 - k))), lineWidth: 2 * (1 - k) + 0.6)
                }
                for s in Self.sparks where t < s.life {
                    let k = t / s.life
                    let drag = (1 - exp(-1.6 * t)) / 1.6
                    let x = origin.x + s.vx * drag
                    let y = origin.y + s.vy * drag + 70 * t * t
                    let r = s.radius * (1 - 0.4 * k)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(palette[s.colorIndex % palette.count].opacity(1 - k * k)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

extension ProviderID {
    /// Spark colors for the Soft Pop menu bar burst
    var burstPalette: [Color] {
        func hex(_ v: UInt32) -> Color {
            Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
        }
        switch self {
        case .antigravity: return [hex(0x4285F4), hex(0xEA4335), hex(0xFBBC04), hex(0x34A853)]
        case .claude:      return [hex(0xD97757), hex(0xE8916F), hex(0xF2B39A), hex(0xB85A3B)]
        case .gpt:         return [hex(0x10A37F), hex(0x0B7A5E), hex(0x34C79F), hex(0x6B7280)]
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
