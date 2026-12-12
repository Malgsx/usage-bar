import SwiftUI
import AppKit

/// Official 24x24 vector brand paths for Antigravity, Claude, and OpenAI/GPT.
/// The paths are built once and never mutated, so sharing them across threads is safe.
enum OfficialBrandPaths {
    nonisolated(unsafe) static let antigravity: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 19.940, y: 20.590))
        p.addCurve(to: CGPoint(x: 21.170, y: 19.360), control1: CGPoint(x: 21.030, y: 21.410), control2: CGPoint(x: 22.670, y: 20.860))
        p.addCurve(to: CGPoint(x: 12.030, y: 3.000), control1: CGPoint(x: 16.670, y: 15.000), control2: CGPoint(x: 17.620, y: 3.000))
        p.addCurve(to: CGPoint(x: 2.890, y: 19.360), control1: CGPoint(x: 6.440, y: 3.000), control2: CGPoint(x: 7.390, y: 15.000))
        p.addCurve(to: CGPoint(x: 4.120, y: 20.590), control1: CGPoint(x: 1.250, y: 21.000), control2: CGPoint(x: 3.030, y: 21.410))
        p.addCurve(to: CGPoint(x: 12.030, y: 12.680), control1: CGPoint(x: 8.350, y: 17.730), control2: CGPoint(x: 8.070, y: 12.680))
        p.addCurve(to: CGPoint(x: 19.940, y: 20.590), control1: CGPoint(x: 15.990, y: 12.680), control2: CGPoint(x: 15.710, y: 17.730))
        return p
    }()

    /// Claude's starburst is all straight segments except one curve, so it is stored as
    /// point lists: lines before the curve, the curve, then lines back to the start.
    private static let claudeLinesBeforeCurve: [(CGFloat, CGFloat)] = [
        (9.432, 13.308), (9.511, 13.078), (9.432, 12.950), (9.201, 12.950), (8.412, 12.902),
        (5.716, 12.829), (3.379, 12.732), (1.114, 12.610), (0.543, 12.489), (0.009, 11.785),
        (0.064, 11.432), (0.543, 11.111), (1.229, 11.171), (2.747, 11.275), (5.024, 11.432),
        (6.675, 11.530), (9.122, 11.785), (9.511, 11.785), (9.565, 11.627), (9.432, 11.530),
        (9.329, 11.432), (6.973, 9.836), (4.423, 8.148), (3.087, 7.176), (2.365, 6.684),
        (2.001, 6.223), (1.843, 5.215), (2.498, 4.493), (3.379, 4.553), (3.603, 4.614),
        (4.496, 5.300), (6.402, 6.776), (8.892, 8.609), (9.256, 8.913), (9.402, 8.809),
        (9.420, 8.737), (9.256, 8.463), (7.902, 6.017), (6.457, 3.527), (5.813, 2.495),
        (5.643, 1.876),
    ]
    private static let claudeLinesAfterCurve: [(CGFloat, CGFloat)] = [
        (6.287, 0.134), (6.700, 0.000), (7.695, 0.134), (8.114, 0.498), (8.734, 1.913),
        (9.735, 4.141), (11.290, 7.170), (11.745, 8.069), (11.988, 8.901), (12.079, 9.156),
        (12.237, 9.156), (12.237, 9.010), (12.364, 7.304), (12.601, 5.209), (12.832, 2.514),
        (12.911, 1.755), (13.287, 0.844), (14.034, 0.352), (14.617, 0.631), (15.096, 1.317),
        (15.030, 1.761), (14.744, 3.612), (14.186, 6.515), (13.821, 8.457), (14.034, 8.457),
        (14.277, 8.215), (15.260, 6.909), (16.912, 4.845), (17.640, 4.025), (18.490, 3.121),
        (19.037, 2.690), (20.069, 2.690), (20.828, 3.819), (20.488, 4.985), (19.425, 6.332),
        (18.545, 7.474), (17.282, 9.174), (16.493, 10.534), (16.566, 10.643), (16.754, 10.625),
        (19.607, 10.018), (21.149, 9.738), (22.989, 9.423), (23.821, 9.811), (23.912, 10.206),
        (23.584, 11.013), (21.617, 11.499), (19.310, 11.961), (15.874, 12.774), (15.831, 12.805),
        (15.880, 12.865), (17.428, 13.011), (18.090, 13.047), (19.711, 13.047), (22.728, 13.272),
        (23.517, 13.794), (23.991, 14.432), (23.912, 14.917), (22.698, 15.537), (21.058, 15.148),
        (17.233, 14.237), (15.922, 13.909), (15.740, 13.909), (15.740, 14.019), (16.833, 15.087),
        (18.836, 16.897), (21.344, 19.228), (21.471, 19.805), (21.150, 20.260), (20.810, 20.212),
        (18.606, 18.554), (17.756, 17.807), (15.831, 16.186), (15.704, 16.186), (15.704, 16.356),
        (16.147, 17.006), (18.490, 20.527), (18.612, 21.608), (18.442, 21.960), (17.835, 22.173),
        (17.167, 22.051), (15.795, 20.127), (14.380, 17.959), (13.239, 16.016), (13.099, 16.095),
        (12.425, 23.350), (12.109, 23.721), (11.381, 24.000), (10.774, 23.539), (10.452, 22.792),
        (10.774, 21.316), (11.162, 19.392), (11.478, 17.862), (11.763, 15.961), (11.933, 15.330),
        (11.921, 15.288), (11.781, 15.306), (10.349, 17.273), (8.169, 20.218), (6.445, 22.063),
        (6.032, 22.227), (5.316, 21.857), (5.382, 21.195), (5.783, 20.606), (8.169, 17.570),
        (9.608, 15.688), (10.537, 14.602), (10.531, 14.444), (10.476, 14.444), (4.138, 18.560),
        (3.008, 18.706), (2.523, 18.250), (2.583, 17.504), (2.814, 17.261), (4.721, 15.949),
    ]

    nonisolated(unsafe) static let claude: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 4.714, y: 15.956))
        for (x, y) in claudeLinesBeforeCurve { p.addLine(to: CGPoint(x: x, y: y)) }
        p.addCurve(to: CGPoint(x: 5.540, y: 1.147), control1: CGPoint(x: 5.583, y: 1.621), control2: CGPoint(x: 5.540, y: 1.409))
        for (x, y) in claudeLinesAfterCurve { p.addLine(to: CGPoint(x: x, y: y)) }
        p.closeSubpath()
        return p
    }()

    nonisolated(unsafe) static let gpt: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 22.282, y: 9.821))
        p.addCurve(to: CGPoint(x: 21.766, y: 4.910), control1: CGPoint(x: 22.825, y: 8.186), control2: CGPoint(x: 22.637, y: 6.397))
        p.addCurve(to: CGPoint(x: 15.256, y: 2.010), control1: CGPoint(x: 20.457, y: 2.632), control2: CGPoint(x: 17.826, y: 1.460))
        p.addCurve(to: CGPoint(x: 9.492, y: 0.131), control1: CGPoint(x: 13.808, y: 0.400), control2: CGPoint(x: 11.611, y: -0.317))
        p.addCurve(to: CGPoint(x: 4.981, y: 4.182), control1: CGPoint(x: 7.373, y: 0.579), control2: CGPoint(x: 5.653, y: 2.123))
        p.addCurve(to: CGPoint(x: 0.983, y: 7.082), control1: CGPoint(x: 3.293, y: 4.528), control2: CGPoint(x: 1.836, y: 5.585))
        p.addCurve(to: CGPoint(x: 1.726, y: 14.178), control1: CGPoint(x: -0.340, y: 9.357), control2: CGPoint(x: -0.040, y: 12.227))
        p.addCurve(to: CGPoint(x: 2.237, y: 19.089), control1: CGPoint(x: 1.181, y: 15.812), control2: CGPoint(x: 1.367, y: 17.602))
        p.addCurve(to: CGPoint(x: 8.751, y: 21.989), control1: CGPoint(x: 3.547, y: 21.369), control2: CGPoint(x: 6.180, y: 22.541))
        p.addCurve(to: CGPoint(x: 13.260, y: 24.000), control1: CGPoint(x: 9.895, y: 23.277), control2: CGPoint(x: 11.538, y: 24.010))
        p.addCurve(to: CGPoint(x: 19.032, y: 19.794), control1: CGPoint(x: 15.894, y: 24.002), control2: CGPoint(x: 18.227, y: 22.302))
        p.addCurve(to: CGPoint(x: 23.029, y: 16.894), control1: CGPoint(x: 20.719, y: 19.447), control2: CGPoint(x: 22.176, y: 18.391))
        p.addCurve(to: CGPoint(x: 22.282, y: 9.821), control1: CGPoint(x: 24.337, y: 14.623), control2: CGPoint(x: 24.035, y: 11.769))
        p.closeSubpath()
        p.move(to: CGPoint(x: 13.260, y: 22.429))
        p.addCurve(to: CGPoint(x: 10.383, y: 21.388), control1: CGPoint(x: 12.209, y: 22.431), control2: CGPoint(x: 11.190, y: 22.062))
        p.addLine(to: CGPoint(x: 10.525, y: 21.308))
        p.addLine(to: CGPoint(x: 15.304, y: 18.550))
        p.addCurve(to: CGPoint(x: 15.696, y: 17.869), control1: CGPoint(x: 15.546, y: 18.408), control2: CGPoint(x: 15.695, y: 18.149))
        p.addLine(to: CGPoint(x: 15.696, y: 11.132))
        p.addLine(to: CGPoint(x: 17.716, y: 12.300))
        p.addCurve(to: CGPoint(x: 17.754, y: 12.352), control1: CGPoint(x: 17.737, y: 12.310), control2: CGPoint(x: 17.751, y: 12.330))
        p.addLine(to: CGPoint(x: 17.754, y: 17.935))
        p.addCurve(to: CGPoint(x: 13.260, y: 22.429), control1: CGPoint(x: 17.749, y: 20.415), control2: CGPoint(x: 15.740, y: 22.424))
        p.closeSubpath()
        p.move(to: CGPoint(x: 3.599, y: 18.304))
        p.addCurve(to: CGPoint(x: 3.065, y: 15.290), control1: CGPoint(x: 3.072, y: 17.393), control2: CGPoint(x: 2.883, y: 16.326))
        p.addLine(to: CGPoint(x: 3.207, y: 15.375))
        p.addLine(to: CGPoint(x: 7.990, y: 18.134))
        p.addCurve(to: CGPoint(x: 8.770, y: 18.134), control1: CGPoint(x: 8.231, y: 18.275), control2: CGPoint(x: 8.529, y: 18.275))
        p.addLine(to: CGPoint(x: 14.613, y: 14.765))
        p.addLine(to: CGPoint(x: 14.613, y: 17.097))
        p.addCurve(to: CGPoint(x: 14.580, y: 17.159), control1: CGPoint(x: 14.612, y: 17.122), control2: CGPoint(x: 14.600, y: 17.145))
        p.addLine(to: CGPoint(x: 9.740, y: 19.950))
        p.addCurve(to: CGPoint(x: 3.599, y: 18.304), control1: CGPoint(x: 7.589, y: 21.189), control2: CGPoint(x: 4.842, y: 20.452))
        p.closeSubpath()
        p.move(to: CGPoint(x: 2.341, y: 7.896))
        p.addCurve(to: CGPoint(x: 4.706, y: 5.923), control1: CGPoint(x: 2.872, y: 6.979), control2: CGPoint(x: 3.710, y: 6.281))
        p.addLine(to: CGPoint(x: 4.706, y: 11.600))
        p.addCurve(to: CGPoint(x: 5.094, y: 12.277), control1: CGPoint(x: 4.703, y: 11.879), control2: CGPoint(x: 4.851, y: 12.139))
        p.addLine(to: CGPoint(x: 10.909, y: 15.631))
        p.addLine(to: CGPoint(x: 8.889, y: 16.799))
        p.addCurve(to: CGPoint(x: 8.818, y: 16.799), control1: CGPoint(x: 8.866, y: 16.811), control2: CGPoint(x: 8.840, y: 16.811))
        p.addLine(to: CGPoint(x: 3.987, y: 14.013))
        p.addCurve(to: CGPoint(x: 2.341, y: 7.872), control1: CGPoint(x: 1.841, y: 12.769), control2: CGPoint(x: 1.105, y: 10.023))
        p.closeSubpath()
        p.move(to: CGPoint(x: 18.937, y: 11.751))
        p.addLine(to: CGPoint(x: 13.104, y: 8.364))
        p.addLine(to: CGPoint(x: 15.119, y: 7.200))
        p.addCurve(to: CGPoint(x: 15.190, y: 7.200), control1: CGPoint(x: 15.141, y: 7.188), control2: CGPoint(x: 15.168, y: 7.188))
        p.addLine(to: CGPoint(x: 20.020, y: 9.991))
        p.addCurve(to: CGPoint(x: 22.253, y: 14.258), control1: CGPoint(x: 21.528, y: 10.861), control2: CGPoint(x: 22.398, y: 12.523))
        p.addCurve(to: CGPoint(x: 19.344, y: 18.096), control1: CGPoint(x: 22.108, y: 15.993), control2: CGPoint(x: 20.975, y: 17.488))
        p.addLine(to: CGPoint(x: 19.344, y: 12.418))
        p.addCurve(to: CGPoint(x: 18.937, y: 11.751), control1: CGPoint(x: 19.335, y: 12.140), control2: CGPoint(x: 19.181, y: 11.886))
        p.closeSubpath()
        p.move(to: CGPoint(x: 20.948, y: 8.728))
        p.addLine(to: CGPoint(x: 20.806, y: 8.643))
        p.addLine(to: CGPoint(x: 16.032, y: 5.861))
        p.addCurve(to: CGPoint(x: 15.247, y: 5.861), control1: CGPoint(x: 15.790, y: 5.719), control2: CGPoint(x: 15.489, y: 5.719))
        p.addLine(to: CGPoint(x: 9.409, y: 9.230))
        p.addLine(to: CGPoint(x: 9.409, y: 6.897))
        p.addCurve(to: CGPoint(x: 9.437, y: 6.836), control1: CGPoint(x: 9.406, y: 6.873), control2: CGPoint(x: 9.417, y: 6.850))
        p.addLine(to: CGPoint(x: 14.268, y: 4.049))
        p.addCurve(to: CGPoint(x: 19.088, y: 4.258), control1: CGPoint(x: 15.779, y: 3.179), control2: CGPoint(x: 17.657, y: 3.260))
        p.addCurve(to: CGPoint(x: 20.948, y: 8.709), control1: CGPoint(x: 20.518, y: 5.256), control2: CGPoint(x: 21.243, y: 6.990))
        p.closeSubpath()
        p.move(to: CGPoint(x: 8.306, y: 12.863))
        p.addLine(to: CGPoint(x: 6.287, y: 11.699))
        p.addCurve(to: CGPoint(x: 6.248, y: 11.643), control1: CGPoint(x: 6.266, y: 11.687), control2: CGPoint(x: 6.252, y: 11.666))
        p.addLine(to: CGPoint(x: 6.248, y: 6.074))
        p.addCurve(to: CGPoint(x: 8.840, y: 2.005), control1: CGPoint(x: 6.251, y: 4.330), control2: CGPoint(x: 7.260, y: 2.745))
        p.addCurve(to: CGPoint(x: 13.624, y: 2.620), control1: CGPoint(x: 10.419, y: 1.266), control2: CGPoint(x: 12.283, y: 1.506))
        p.addLine(to: CGPoint(x: 13.482, y: 2.701))
        p.addLine(to: CGPoint(x: 8.704, y: 5.459))
        p.addCurve(to: CGPoint(x: 8.311, y: 6.140), control1: CGPoint(x: 8.462, y: 5.601), control2: CGPoint(x: 8.313, y: 5.860))
        p.closeSubpath()
        p.move(to: CGPoint(x: 9.404, y: 10.498))
        p.addLine(to: CGPoint(x: 12.006, y: 8.998))
        p.addLine(to: CGPoint(x: 14.613, y: 10.498))
        p.addLine(to: CGPoint(x: 14.613, y: 13.497))
        p.addLine(to: CGPoint(x: 12.016, y: 14.997))
        p.addLine(to: CGPoint(x: 9.409, y: 13.497))
        p.closeSubpath()
        return p
    }()

    /// Cursor / Grok Build isometric hexagon with faceted inner cutout (24x24 viewBox)
    static let cursor: CGPath = {
        let p = CGMutablePath()
        // Outer hexagon (clockwise)
        p.move(to: CGPoint(x: 12.0, y: 2.0))
        p.addLine(to: CGPoint(x: 20.66, y: 7.0))
        p.addLine(to: CGPoint(x: 20.66, y: 17.0))
        p.addLine(to: CGPoint(x: 12.0, y: 22.0))
        p.addLine(to: CGPoint(x: 3.34, y: 17.0))
        p.addLine(to: CGPoint(x: 3.34, y: 7.0))
        p.closeSubpath()
        // Inner right-pointing prism cutout (even-odd)
        p.move(to: CGPoint(x: 12.0, y: 5.8))
        p.addLine(to: CGPoint(x: 18.2, y: 12.0))
        p.addLine(to: CGPoint(x: 12.0, y: 18.2))
        p.addLine(to: CGPoint(x: 12.0, y: 12.0))
        p.addLine(to: CGPoint(x: 6.4, y: 8.8))
        p.closeSubpath()
        return p
    }()

    /// Generic 4-point spark mark for any other T3 provider that reports usage (24x24 viewBox)
    static let generic: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 12.0, y: 2.0))
        p.addCurve(to: CGPoint(x: 22.0, y: 12.0), control1: CGPoint(x: 13.8, y: 8.2), control2: CGPoint(x: 15.8, y: 10.2))
        p.addCurve(to: CGPoint(x: 12.0, y: 22.0), control1: CGPoint(x: 15.8, y: 13.8), control2: CGPoint(x: 13.8, y: 15.8))
        p.addCurve(to: CGPoint(x: 2.0, y: 12.0), control1: CGPoint(x: 10.2, y: 15.8), control2: CGPoint(x: 8.2, y: 13.8))
        p.addCurve(to: CGPoint(x: 12.0, y: 2.0), control1: CGPoint(x: 8.2, y: 10.2), control2: CGPoint(x: 10.2, y: 8.2))
        p.closeSubpath()
        return p
    }()

    static func path(for provider: ProviderID) -> CGPath {
        switch provider {
        case .antigravity: return antigravity
        case .claude: return claude
        case .gpt: return gpt
        case .cursor: return cursor
        case .other: return generic
        }
    }
}

/// Official brand color schemes matching T3 Code's icons:
/// - Antigravity: Google Blue base with Green (left), Yellow (top peak), and Red (right) soft radial glows
/// - Claude: Anthropic terracotta coral (#D97757)
/// - GPT: Adaptive monochrome foreground (labelColor / .primary)
enum OfficialBrandColors {
    static let claudeNS = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1.0) // #D97757
    static let claudeSwiftUI = Color(red: 0.851, green: 0.467, blue: 0.341)

    static let googleBlue   = NSColor(srgbRed: 0.259, green: 0.522, blue: 0.957, alpha: 1.0) // #4285F4
    static let googleGreen  = NSColor(srgbRed: 0.204, green: 0.659, blue: 0.325, alpha: 1.0) // #34A853
    static let googleYellow = NSColor(srgbRed: 0.984, green: 0.737, blue: 0.016, alpha: 1.0) // #FBBC04
    static let googleRed    = NSColor(srgbRed: 0.918, green: 0.263, blue: 0.208, alpha: 1.0) // #EA4335

    /// Draws the official Antigravity multi-radial spectrum into a 24x24 clipped CGContext
    static func drawAntigravitySpectrum(in ctx: CGContext) {
        let cs = CGColorSpaceCreateDeviceRGB()

        // 1. Vivid Google Blue base (keeps both legs and inner arch blue)
        ctx.setFillColor(googleBlue.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: 24, height: 24))

        func radialGlow(_ color: NSColor, center: CGPoint, radius: CGFloat, peakAlpha: CGFloat = 0.98) {
            let colors = [
                color.withAlphaComponent(peakAlpha).cgColor,
                color.withAlphaComponent(peakAlpha * 0.55).cgColor,
                color.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locs: [CGFloat] = [0.0, 0.48, 1.0]
            if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: locs) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: center,
                    startRadius: 0,
                    endCenter: center,
                    endRadius: radius,
                    options: []
                )
            }
        }

        // 2. Green on upper-left shoulder
        radialGlow(googleGreen, center: CGPoint(x: 7.2, y: 9.8), radius: 7.2, peakAlpha: 0.95)
        // 3. Red on upper-right shoulder
        radialGlow(googleRed, center: CGPoint(x: 16.2, y: 9.0), radius: 7.2, peakAlpha: 0.95)
        // 4. Yellow crowning the top peak
        radialGlow(googleYellow, center: CGPoint(x: 11.8, y: 4.0), radius: 6.4, peakAlpha: 1.0)
    }
}

/// Renders the official brand logo for the macOS menu bar, optically centered in an 18x18 pt image.
/// Antigravity and Claude render in full official color; GPT renders as an adaptive template image.
/// The image is drawn on demand, so it stays sharp at any display scale.
func makeMenuBarIcon(provider: ProviderID) -> NSImage {
    let canvasSize = NSSize(width: 18, height: 18)
    let image = NSImage(size: canvasSize, flipped: true) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

        // Draw exact official 24x24 logo scaled cleanly to 15x15 pt, centered inside 18x18 pt
        let drawSize: CGFloat = 15.0
        let pad: CGFloat = (rect.width - drawSize) / 2.0
        let scale = drawSize / 24.0
        ctx.saveGState()
        ctx.translateBy(x: pad, y: pad)
        ctx.scaleBy(x: scale, y: scale)
        ctx.addPath(OfficialBrandPaths.path(for: provider))

        switch provider {
        case .antigravity:
            ctx.clip()
            OfficialBrandColors.drawAntigravitySpectrum(in: ctx)
        case .claude:
            ctx.setFillColor(OfficialBrandColors.claudeNS.cgColor)
            ctx.fillPath()
        case .gpt, .other:
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath()
        case .cursor:
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath(using: .evenOdd)
        }

        ctx.restoreGState()
        return true
    }
    // Monochrome icons use template mode so they adapt automatically to dark/light macOS menu bars
    image.isTemplate = (provider != .antigravity && provider != .claude)
    return image
}

/// Official brand logo view for SwiftUI popover cards.
struct PixelLogoView: View {
    let provider: ProviderID
    var size: CGFloat = 16

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / 24.0
            let ox = (canvasSize.width - side) / 2.0
            let oy = (canvasSize.height - side) / 2.0
            let transform = CGAffineTransform(translationX: ox, y: oy).scaledBy(x: scale, y: scale)
            let scaledPath = Path(OfficialBrandPaths.path(for: provider)).applying(transform)

            switch provider {
            case .antigravity:
                context.drawLayer { layer in
                    layer.clip(to: scaledPath)
                    let fullRect = CGRect(x: ox, y: oy, width: side, height: side)
                    layer.fill(Path(fullRect), with: .color(Color(red: 0.259, green: 0.522, blue: 0.957)))

                    func glow(_ c: Color, gx: CGFloat, gy: CGFloat, r: CGFloat, peak: Double = 0.95) {
                        let center = CGPoint(x: ox + gx * scale, y: oy + gy * scale)
                        let radius = r * scale
                        let g = Gradient(stops: [
                            .init(color: c.opacity(peak), location: 0.0),
                            .init(color: c.opacity(peak * 0.55), location: 0.48),
                            .init(color: c.opacity(0.0), location: 1.0)
                        ])
                        layer.fill(
                            Path(fullRect),
                            with: .radialGradient(g, center: center, startRadius: 0, endRadius: radius)
                        )
                    }

                    glow(Color(red: 0.204, green: 0.659, blue: 0.325), gx: 7.2, gy: 9.8, r: 7.2, peak: 0.95)
                    glow(Color(red: 0.918, green: 0.263, blue: 0.208), gx: 16.2, gy: 9.0, r: 7.2, peak: 0.95)
                    glow(Color(red: 0.984, green: 0.737, blue: 0.016), gx: 11.8, gy: 4.0, r: 6.4, peak: 1.0)
                }
            case .claude:
                context.fill(scaledPath, with: .color(OfficialBrandColors.claudeSwiftUI))
            case .gpt, .other:
                context.fill(scaledPath, with: .color(.primary))
            case .cursor:
                context.fill(scaledPath, with: .color(.primary), style: FillStyle(eoFill: true))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
