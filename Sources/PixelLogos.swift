import SwiftUI
import AppKit

/// Official 24x24 vector brand paths for Antigravity, Claude, and OpenAI/GPT,
/// plus a 16x16 pixelated explosion burst for the 50% menu bar flash.
enum OfficialBrandPaths {
    static let antigravity: CGPath = {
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

    static let claude: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 4.714, y: 15.956))
        p.addLine(to: CGPoint(x: 9.432, y: 13.308))
        p.addLine(to: CGPoint(x: 9.511, y: 13.078))
        p.addLine(to: CGPoint(x: 9.432, y: 12.950))
        p.addLine(to: CGPoint(x: 9.201, y: 12.950))
        p.addLine(to: CGPoint(x: 8.412, y: 12.902))
        p.addLine(to: CGPoint(x: 5.716, y: 12.829))
        p.addLine(to: CGPoint(x: 3.379, y: 12.732))
        p.addLine(to: CGPoint(x: 1.114, y: 12.610))
        p.addLine(to: CGPoint(x: 0.543, y: 12.489))
        p.addLine(to: CGPoint(x: 0.009, y: 11.785))
        p.addLine(to: CGPoint(x: 0.064, y: 11.432))
        p.addLine(to: CGPoint(x: 0.543, y: 11.111))
        p.addLine(to: CGPoint(x: 1.229, y: 11.171))
        p.addLine(to: CGPoint(x: 2.747, y: 11.275))
        p.addLine(to: CGPoint(x: 5.024, y: 11.432))
        p.addLine(to: CGPoint(x: 6.675, y: 11.530))
        p.addLine(to: CGPoint(x: 9.122, y: 11.785))
        p.addLine(to: CGPoint(x: 9.511, y: 11.785))
        p.addLine(to: CGPoint(x: 9.565, y: 11.627))
        p.addLine(to: CGPoint(x: 9.432, y: 11.530))
        p.addLine(to: CGPoint(x: 9.329, y: 11.432))
        p.addLine(to: CGPoint(x: 6.973, y: 9.836))
        p.addLine(to: CGPoint(x: 4.423, y: 8.148))
        p.addLine(to: CGPoint(x: 3.087, y: 7.176))
        p.addLine(to: CGPoint(x: 2.365, y: 6.684))
        p.addLine(to: CGPoint(x: 2.001, y: 6.223))
        p.addLine(to: CGPoint(x: 1.843, y: 5.215))
        p.addLine(to: CGPoint(x: 2.498, y: 4.493))
        p.addLine(to: CGPoint(x: 3.379, y: 4.553))
        p.addLine(to: CGPoint(x: 3.603, y: 4.614))
        p.addLine(to: CGPoint(x: 4.496, y: 5.300))
        p.addLine(to: CGPoint(x: 6.402, y: 6.776))
        p.addLine(to: CGPoint(x: 8.892, y: 8.609))
        p.addLine(to: CGPoint(x: 9.256, y: 8.913))
        p.addLine(to: CGPoint(x: 9.402, y: 8.809))
        p.addLine(to: CGPoint(x: 9.420, y: 8.737))
        p.addLine(to: CGPoint(x: 9.256, y: 8.463))
        p.addLine(to: CGPoint(x: 7.902, y: 6.017))
        p.addLine(to: CGPoint(x: 6.457, y: 3.527))
        p.addLine(to: CGPoint(x: 5.813, y: 2.495))
        p.addLine(to: CGPoint(x: 5.643, y: 1.876))
        p.addCurve(to: CGPoint(x: 5.540, y: 1.147), control1: CGPoint(x: 5.583, y: 1.621), control2: CGPoint(x: 5.540, y: 1.409))
        p.addLine(to: CGPoint(x: 6.287, y: 0.134))
        p.addLine(to: CGPoint(x: 6.700, y: 0.000))
        p.addLine(to: CGPoint(x: 7.695, y: 0.134))
        p.addLine(to: CGPoint(x: 8.114, y: 0.498))
        p.addLine(to: CGPoint(x: 8.734, y: 1.913))
        p.addLine(to: CGPoint(x: 9.735, y: 4.141))
        p.addLine(to: CGPoint(x: 11.290, y: 7.170))
        p.addLine(to: CGPoint(x: 11.745, y: 8.069))
        p.addLine(to: CGPoint(x: 11.988, y: 8.901))
        p.addLine(to: CGPoint(x: 12.079, y: 9.156))
        p.addLine(to: CGPoint(x: 12.237, y: 9.156))
        p.addLine(to: CGPoint(x: 12.237, y: 9.010))
        p.addLine(to: CGPoint(x: 12.364, y: 7.304))
        p.addLine(to: CGPoint(x: 12.601, y: 5.209))
        p.addLine(to: CGPoint(x: 12.832, y: 2.514))
        p.addLine(to: CGPoint(x: 12.911, y: 1.755))
        p.addLine(to: CGPoint(x: 13.287, y: 0.844))
        p.addLine(to: CGPoint(x: 14.034, y: 0.352))
        p.addLine(to: CGPoint(x: 14.617, y: 0.631))
        p.addLine(to: CGPoint(x: 15.096, y: 1.317))
        p.addLine(to: CGPoint(x: 15.030, y: 1.761))
        p.addLine(to: CGPoint(x: 14.744, y: 3.612))
        p.addLine(to: CGPoint(x: 14.186, y: 6.515))
        p.addLine(to: CGPoint(x: 13.821, y: 8.457))
        p.addLine(to: CGPoint(x: 14.034, y: 8.457))
        p.addLine(to: CGPoint(x: 14.277, y: 8.215))
        p.addLine(to: CGPoint(x: 15.260, y: 6.909))
        p.addLine(to: CGPoint(x: 16.912, y: 4.845))
        p.addLine(to: CGPoint(x: 17.640, y: 4.025))
        p.addLine(to: CGPoint(x: 18.490, y: 3.121))
        p.addLine(to: CGPoint(x: 19.037, y: 2.690))
        p.addLine(to: CGPoint(x: 20.069, y: 2.690))
        p.addLine(to: CGPoint(x: 20.828, y: 3.819))
        p.addLine(to: CGPoint(x: 20.488, y: 4.985))
        p.addLine(to: CGPoint(x: 19.425, y: 6.332))
        p.addLine(to: CGPoint(x: 18.545, y: 7.474))
        p.addLine(to: CGPoint(x: 17.282, y: 9.174))
        p.addLine(to: CGPoint(x: 16.493, y: 10.534))
        p.addLine(to: CGPoint(x: 16.566, y: 10.643))
        p.addLine(to: CGPoint(x: 16.754, y: 10.625))
        p.addLine(to: CGPoint(x: 19.607, y: 10.018))
        p.addLine(to: CGPoint(x: 21.149, y: 9.738))
        p.addLine(to: CGPoint(x: 22.989, y: 9.423))
        p.addLine(to: CGPoint(x: 23.821, y: 9.811))
        p.addLine(to: CGPoint(x: 23.912, y: 10.206))
        p.addLine(to: CGPoint(x: 23.584, y: 11.013))
        p.addLine(to: CGPoint(x: 21.617, y: 11.499))
        p.addLine(to: CGPoint(x: 19.310, y: 11.961))
        p.addLine(to: CGPoint(x: 15.874, y: 12.774))
        p.addLine(to: CGPoint(x: 15.831, y: 12.805))
        p.addLine(to: CGPoint(x: 15.880, y: 12.865))
        p.addLine(to: CGPoint(x: 17.428, y: 13.011))
        p.addLine(to: CGPoint(x: 18.090, y: 13.047))
        p.addLine(to: CGPoint(x: 19.711, y: 13.047))
        p.addLine(to: CGPoint(x: 22.728, y: 13.272))
        p.addLine(to: CGPoint(x: 23.517, y: 13.794))
        p.addLine(to: CGPoint(x: 23.991, y: 14.432))
        p.addLine(to: CGPoint(x: 23.912, y: 14.917))
        p.addLine(to: CGPoint(x: 22.698, y: 15.537))
        p.addLine(to: CGPoint(x: 21.058, y: 15.148))
        p.addLine(to: CGPoint(x: 17.233, y: 14.237))
        p.addLine(to: CGPoint(x: 15.922, y: 13.909))
        p.addLine(to: CGPoint(x: 15.740, y: 13.909))
        p.addLine(to: CGPoint(x: 15.740, y: 14.019))
        p.addLine(to: CGPoint(x: 16.833, y: 15.087))
        p.addLine(to: CGPoint(x: 18.836, y: 16.897))
        p.addLine(to: CGPoint(x: 21.344, y: 19.228))
        p.addLine(to: CGPoint(x: 21.471, y: 19.805))
        p.addLine(to: CGPoint(x: 21.150, y: 20.260))
        p.addLine(to: CGPoint(x: 20.810, y: 20.212))
        p.addLine(to: CGPoint(x: 18.606, y: 18.554))
        p.addLine(to: CGPoint(x: 17.756, y: 17.807))
        p.addLine(to: CGPoint(x: 15.831, y: 16.186))
        p.addLine(to: CGPoint(x: 15.704, y: 16.186))
        p.addLine(to: CGPoint(x: 15.704, y: 16.356))
        p.addLine(to: CGPoint(x: 16.147, y: 17.006))
        p.addLine(to: CGPoint(x: 18.490, y: 20.527))
        p.addLine(to: CGPoint(x: 18.612, y: 21.608))
        p.addLine(to: CGPoint(x: 18.442, y: 21.960))
        p.addLine(to: CGPoint(x: 17.835, y: 22.173))
        p.addLine(to: CGPoint(x: 17.167, y: 22.051))
        p.addLine(to: CGPoint(x: 15.795, y: 20.127))
        p.addLine(to: CGPoint(x: 14.380, y: 17.959))
        p.addLine(to: CGPoint(x: 13.239, y: 16.016))
        p.addLine(to: CGPoint(x: 13.099, y: 16.095))
        p.addLine(to: CGPoint(x: 12.425, y: 23.350))
        p.addLine(to: CGPoint(x: 12.109, y: 23.721))
        p.addLine(to: CGPoint(x: 11.381, y: 24.000))
        p.addLine(to: CGPoint(x: 10.774, y: 23.539))
        p.addLine(to: CGPoint(x: 10.452, y: 22.792))
        p.addLine(to: CGPoint(x: 10.774, y: 21.316))
        p.addLine(to: CGPoint(x: 11.162, y: 19.392))
        p.addLine(to: CGPoint(x: 11.478, y: 17.862))
        p.addLine(to: CGPoint(x: 11.763, y: 15.961))
        p.addLine(to: CGPoint(x: 11.933, y: 15.330))
        p.addLine(to: CGPoint(x: 11.921, y: 15.288))
        p.addLine(to: CGPoint(x: 11.781, y: 15.306))
        p.addLine(to: CGPoint(x: 10.349, y: 17.273))
        p.addLine(to: CGPoint(x: 8.169, y: 20.218))
        p.addLine(to: CGPoint(x: 6.445, y: 22.063))
        p.addLine(to: CGPoint(x: 6.032, y: 22.227))
        p.addLine(to: CGPoint(x: 5.316, y: 21.857))
        p.addLine(to: CGPoint(x: 5.382, y: 21.195))
        p.addLine(to: CGPoint(x: 5.783, y: 20.606))
        p.addLine(to: CGPoint(x: 8.169, y: 17.570))
        p.addLine(to: CGPoint(x: 9.608, y: 15.688))
        p.addLine(to: CGPoint(x: 10.537, y: 14.602))
        p.addLine(to: CGPoint(x: 10.531, y: 14.444))
        p.addLine(to: CGPoint(x: 10.476, y: 14.444))
        p.addLine(to: CGPoint(x: 4.138, y: 18.560))
        p.addLine(to: CGPoint(x: 3.008, y: 18.706))
        p.addLine(to: CGPoint(x: 2.523, y: 18.250))
        p.addLine(to: CGPoint(x: 2.583, y: 17.504))
        p.addLine(to: CGPoint(x: 2.814, y: 17.261))
        p.addLine(to: CGPoint(x: 4.721, y: 15.949))
        p.closeSubpath()
        return p
    }()

    static let gpt: CGPath = {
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

    static func path(for provider: ProviderID) -> CGPath {
        switch provider {
        case .antigravity: return antigravity
        case .claude: return claude
        case .gpt: return gpt
        }
    }
}

/// Crisp 16x16 pixel explosion starburst for the 50% menu bar flash.
enum PixelPatterns {
    static let gridSize = 16

    static let burst: [(Int, Int, Double)] = {
        let rows = [
            ".......XX.......",
            "X..............X",
            ".XX....XX....XX.",
            "..XXX..XX..XXX..",
            "...XXXXXXXXXX...",
            "...XXXXXXXXXX...",
            "..XXXXXXXXXXXX..",
            "X.XXXXXXXXXXXX.X",
            "X.XXXXXXXXXXXX.X",
            "..XXXXXXXXXXXX..",
            "...XXXXXXXXXX...",
            "...XXXXXXXXXX...",
            "..XXX..XX..XXX..",
            ".XX....XX....XX.",
            "X..............X",
            ".......XX......."
        ]
        var pts: [(Int, Int, Double)] = []
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "X" {
                pts.append((x, y, 1.0))
            }
        }
        return pts
    }()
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
/// - Antigravity & Claude render in full official color; GPT renders as a crisp adaptive template image.
/// - While exploding, renders the 16x16 pixel orange/yellow burst.
func makeMenuBarPixelIcon(provider: ProviderID, exploding: Bool = false) -> NSImage {
    let canvasSize = NSSize(width: 18, height: 18)
    let image = NSImage(size: canvasSize, flipped: true) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

        if exploding {
            let cell: CGFloat = 1.0
            let offset: CGFloat = (rect.width - CGFloat(PixelPatterns.gridSize) * cell) / 2.0
            for (x, y, alpha) in PixelPatterns.burst {
                let isCore = x >= 6 && x <= 9 && y >= 6 && y <= 9
                let color = isCore ? NSColor.systemYellow : NSColor.systemOrange
                color.withAlphaComponent(alpha).setFill()
                NSBezierPath(rect: NSRect(
                    x: offset + CGFloat(x) * cell,
                    y: offset + CGFloat(y) * cell,
                    width: cell,
                    height: cell
                )).fill()
            }
            return true
        }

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
        case .gpt:
            ctx.setFillColor(NSColor.labelColor.cgColor)
            ctx.fillPath()
        }

        ctx.restoreGState()
        return true
    }
    // GPT is monochrome template so it adapts automatically to dark/light macOS menu bars
    image.isTemplate = (!exploding && provider == .gpt)
    return image
}

/// Official brand logo view for SwiftUI popover cards.
struct PixelLogoView: View {
    let provider: ProviderID
    var size: CGFloat = 16
    var color: Color = .primary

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
            case .gpt:
                context.fill(scaledPath, with: .color(.primary))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
