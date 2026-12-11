import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: UsageStore
    var onQuit: () -> Void

    private var footerStatusText: String {
        switch store.refreshStatus {
        case .refreshing: return "Refreshing…"
        case .updated: return "Usage updated"
        case .partial: return "Some readings unchanged"
        case .cached: return "Refresh failed · cached"
        case .unchanged: return "No new readings"
        case .idle: break
        }
        if let checked = store.latestCheckedAt {
            return "Checked \(checked.formatted(date: .omitted, time: .shortened))"
        }
        if let updated = store.lastUpdated {
            return "Synced \(updated.formatted(date: .omitted, time: .shortened))"
        }
        return "Waiting for T3 cache…"
    }

    private var footerTooltip: String {
        var parts: [String] = []
        if let checked = store.latestCheckedAt {
            parts.append("T3 Code last checked \(checked.formatted(date: .omitted, time: .standard))")
        }
        if let updated = store.lastUpdated {
            parts.append("Usage Bar synced \(updated.formatted(date: .omitted, time: .standard))")
        }
        return parts.isEmpty ? "Waiting for T3 Code cache" : parts.joined(separator: " · ")
    }

    private var accountRows: some View {
        VStack(spacing: 1) {
            ForEach(store.effectiveProviders) { usage in
                ProviderRowView(
                    usage: usage,
                    now: store.now,
                    isSelected: store.selectedProvider == usage.id,
                    isExpanded: store.expandedProvider == usage.id,
                    explosionDate: store.explosionTriggers[usage.id],
                    refill: store.refills[usage.id],
                    onSelect: {
                        withAnimation(.snappy(duration: 0.2)) {
                            store.select(usage.id)
                        }
                    }
                )
                if usage.id != store.providers.last?.id {
                    Divider().opacity(0.35)
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Minimal bold header
            HStack(spacing: 8) {
                PixelLogoView(provider: store.selectedUsage?.provider ?? .antigravity, size: 16)
                Text("Usage")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(-0.3)

                Spacer()

                Button(action: { store.triggerTestExplosion() }) {
                    Text("Test 50%")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.primary.opacity(0.07))
                        )
                }
                .buttonStyle(.plain)
                .disabled(store.providers.isEmpty)
                .help("Preview the 50% explosion on \(store.selectedUsage?.account.displayName ?? "Usage Bar")")

                Button(action: store.refreshNow) {
                    Group {
                        if store.refreshStatus == .refreshing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(store.refreshStatus == .refreshing)
                .accessibilityLabel("Refresh usage")
                .help("Refresh usage")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().opacity(0.4)

            if store.providers.isEmpty {
                Text("No enabled accounts in T3 Code")
                    .foregroundStyle(.secondary)
                    .padding()
            } else if store.providers.count > 5 {
                ScrollView { accountRows }
                    .frame(height: 420)
            } else {
                accountRows
            }

            Divider().opacity(0.4)

            // Minimal footer: pinned lab · freshness · quit
            HStack(spacing: 8) {
                Text("Menu bar · \(store.selectedUsage?.account.displayName ?? "Usage Bar")")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)

                Spacer(minLength: 4)

                Text(footerStatusText)
                    .layoutPriority(store.refreshStatus == .idle ? 0 : 2)
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .help(footerTooltip)

                Button("Quit") {
                    onQuit()
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .frame(width: 328)
        .fixedSize(horizontal: false, vertical: true)
        .background(VisualEffectBackground())
    }
}

/// Red when critical, orange at 50% left or less, else `normal`
private func severityColor(critical: Bool, halfway: Bool, normal: Color) -> Color {
    if critical { return Color(red: 0.96, green: 0.26, blue: 0.24) }
    if halfway { return Color(red: 0.98, green: 0.62, blue: 0.14) }
    return normal
}

/// Crisp damped horizontal shake. Each whole-number step of `animatableData` plays one shake,
/// so incrementing the value inside `withAnimation(.linear)` runs it exactly once.
private struct DampedShakeEffect: GeometryEffect {
    var animatableData: CGFloat
    var amplitude: CGFloat = 5
    var oscillations: CGFloat = 4

    func effectValue(size: CGSize) -> ProjectionTransform {
        let t = animatableData - floor(animatableData)
        let dx = amplitude * sin(t * .pi * 2 * oscillations) * pow(1 - t, 2)
        // Snap to half points so the card never renders blurry mid-shake
        let snapped = (dx * 2).rounded() / 2
        return ProjectionTransform(CGAffineTransform(translationX: snapped, y: 0))
    }
}

@MainActor
private final class RowEffectsState: ObservableObject {
    @Published var shakeCount: CGFloat = 0
    @Published var notchGlowing = false
    var glowToken = 0
}

private struct ProviderRowView: View {
    let usage: ProviderUsage
    let now: Date
    let isSelected: Bool
    let isExpanded: Bool
    let explosionDate: Date?
    let refill: QuotaRefill?
    let onSelect: () -> Void

    // ObservableObject + @StateObject instead of @State: @State is a macro that needs
    // full Xcode's SwiftUIMacros plugin, so this keeps the app buildable with only
    // the Command Line Tools.
    @StateObject private var fx = RowEffectsState()

    private static let glowColor = Color(red: 1.0, green: 0.62, blue: 0.16)

    private var accentColor: Color {
        severityColor(critical: usage.isCritical, halfway: usage.isHalfwayOrMore, normal: .primary)
    }

    private var barFillFraction: CGFloat {
        guard usage.isAvailable else { return 0 }
        return CGFloat(usage.headlineRemainingPercent / 100.0)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                Button(action: onSelect) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 8) {
                            PixelLogoView(provider: usage.provider, size: 16)

                            Text(usage.account.displayName)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(usage.account.displayName)
                                .font(.system(size: 12.5, weight: .bold))
                                .tracking(-0.2)
                                .foregroundStyle(.primary)

                            Spacer()

                            if usage.isAvailable {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text("\(usage.remainingPercent)%")
                                        .font(.system(size: 18, weight: .heavy))
                                        .monospacedDigit()
                                        .tracking(-0.6)
                                        .foregroundStyle(accentColor)

                                    Text("left")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.secondary)

                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(.tertiary)
                                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                                        .padding(.leading, 1)
                                }
                            } else {
                                Text("—")
                                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        // Crisp minimal remaining bar with 50% threshold notch (matches T3 Code's remaining fill)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(Color.primary.opacity(0.11))

                                QuotaFill(fraction: barFillFraction, color: accentColor,
                                          previous: refill.map { CGFloat($0.previous.headlineRemainingPercent / 100) },
                                          started: refill?.started)

                                // 50% notch: quiet tick normally, glows during the explosion
                                Rectangle()
                                    .fill(fx.notchGlowing ? Self.glowColor : Color.primary.opacity(0.28))
                                    .frame(width: fx.notchGlowing ? 2 : 1, height: fx.notchGlowing ? 9 : 7)
                                    .shadow(
                                        color: Self.glowColor.opacity(fx.notchGlowing ? 0.85 : 0),
                                        radius: fx.notchGlowing ? 3.5 : 0
                                    )
                                    .offset(x: (geo.size.width * 0.5 - (fx.notchGlowing ? 1 : 0.5)).rounded())
                            }
                        }
                        .frame(height: 5)

                        HStack {
                            Text(usage.isAvailable
                                ? (usage.primaryWindow?.label ?? "\(usage.remainingPercent)% left")
                                : (usage.unavailableMessage ?? "No local quota data"))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            if usage.isAvailable {
                                Text(usage.resetLabel(relativeTo: now))
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let banked = usage.bankedResetsLabel {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.counterclockwise.circle")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(refill == nil ? banked : "Quota reset")
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .foregroundStyle(refill == nil ? Color.secondary : Color.green)
                            .help("Banked resets reported by Codex for your ChatGPT plan")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(isSelected
                    ? "\(usage.account.displayName) is pinned to the menu bar"
                    : "Pin \(usage.account.displayName) to the menu bar")

                if isExpanded && !usage.windows.isEmpty {
                    VStack(spacing: 9) {
                        ForEach(usage.windows) { w in
                            WindowSubRow(window: w, now: now, refill: refill)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                    .padding(.top, 2)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }

            // 50% Explosion Overlay directly over the provider card
            ExplosionCanvasView(
                triggerDate: explosionDate,
                label: "\(usage.account.displayName.uppercased()) · \(usage.remainingPercent)% LEFT",
                duration: 1.8,
                palette: usage.provider.burstPalette
            )
        }
        .background(Color.primary.opacity(isSelected ? 0.045 : 0))
        // Sleek 2.5pt accent bar marking the lab pinned to the menu bar
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(accentColor)
                .frame(width: 2.5)
                .opacity(isSelected ? 1 : 0)
        }
        .modifier(DampedShakeEffect(animatableData: fx.shakeCount))
        .onChange(of: explosionDate) { _, newValue in
            guard newValue != nil else { return }
            playExplosionFeedback()
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func playExplosionFeedback() {
        withAnimation(.linear(duration: 0.42)) {
            fx.shakeCount += 1
        }

        fx.glowToken += 1
        let token = fx.glowToken
        let fx = fx
        withAnimation(.easeOut(duration: 0.1)) {
            fx.notchGlowing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) {
            guard fx.glowToken == token else { return }
            withAnimation(.easeOut(duration: 0.35)) {
                fx.notchGlowing = false
            }
        }
    }
}

private struct WindowSubRow: View {
    let window: UsageWindow
    let now: Date

    let refill: QuotaRefill?

    private var fillColor: Color {
        severityColor(critical: window.isCritical, halfway: window.isHalfwayOrMore, normal: .primary.opacity(0.85))
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text(window.label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if let reset = window.resetCountdown(relativeTo: now) {
                    Text(reset)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .fixedSize()
                }
                Text("\(window.remainingPercent)% left")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(window.isHalfwayOrMore ? fillColor : .primary)
                    .fixedSize()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                    let old = refill?.previous.windows.first { $0.id == window.id }
                    QuotaFill(fraction: CGFloat(window.clampedRemainingPercent / 100), color: fillColor,
                              previous: old.map { CGFloat($0.clampedRemainingPercent / 100) },
                              started: refill?.started)
                }
            }
            .frame(height: 3)
        }
    }
}

private struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Only run a frame clock during a refill. Normal readings keep their short transition.
private struct QuotaFill: View {
    let fraction: CGFloat
    let color: Color
    let previous: CGFloat?
    let started: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            if let started, let previous, previous < fraction, !reduceMotion {
                TimelineView(.animation) { frame in
                    let elapsed = max(0, frame.date.timeIntervalSince(started))
                    let t = min(1, elapsed / 1.1)
                    let progress = t * t * (3 - 2 * t)
                    let width = geo.size.width * (previous + (fraction - previous) * progress)
                    let glow = max(0, min(1, (1.7 - elapsed) / 0.6))
                    Capsule()
                        .fill(color)
                        .overlay {
                            Capsule().fill(LinearGradient(colors: [.green, .mint, .white],
                                                          startPoint: .leading, endPoint: .trailing))
                                .opacity(glow)
                        }
                        .frame(width: width)
                        .shadow(color: .mint.opacity(0.65 * glow), radius: 3)
                }
            } else {
                Capsule().fill(color)
                    .frame(width: geo.size.width * fraction)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: fraction)
            }
        }
    }
}
