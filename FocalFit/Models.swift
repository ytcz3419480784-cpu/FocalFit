import Foundation

enum FaceShape: String, CaseIterable {
    case oval
    case round
    case square
    case long
    case heart
    case diamond
    case mixed

    var displayName: String {
        switch self {
        case .oval:
            return "鹅蛋脸 / 均衡轮廓"
        case .round:
            return "圆脸 / 宽脸"
        case .square:
            return "方脸 / 强下颌"
        case .long:
            return "长脸 / 窄脸"
        case .heart:
            return "心形脸"
        case .diamond:
            return "菱形脸"
        case .mixed:
            return "混合轮廓"
        }
    }

    var baseEquivalentFocalLength: Double {
        switch self {
        case .oval:
            return 52
        case .round:
            return 58
        case .square:
            return 62
        case .long:
            return 46
        case .heart:
            return 54
        case .diamond:
            return 58
        case .mixed:
            return 54
        }
    }
}

struct FaceMetrics {
    /// Face bounding-box height divided by width, measured in pixels.
    let faceAspectRatio: Double
    let jawToCheekRatio: Double
    let foreheadToCheekRatio: Double

    /// These are 2D proxy indices in the range 0...1.
    /// They are useful for the first experiment, but are not physical depth in millimetres.
    let noseProjection: Double
    let midfaceDepth: Double
    let eyeSpacingRatio: Double

    let yaw: Double
    let roll: Double
    let detectionConfidence: Double
}

struct PortraitRecommendation {
    let zoom: Double
    let equivalentFocalLengthMM: Int
    let baseFocalLengthMM: Double
    let faceShape: FaceShape
    let shapeConfidence: Double
    let featureTags: [String]
    let reason: String
    let metrics: FaceMetrics

    var oneDecimalZoom: String {
        String(format: "%.1f×", zoom)
    }

    static let demo = PortraitRecommendation(
        zoom: 2.4,
        equivalentFocalLengthMM: 58,
        baseFocalLengthMM: 24,
        faceShape: .square,
        shapeConfidence: 0.76,
        featureTags: ["方脸 / 强下颌", "下颌轮廓清晰", "鼻部起伏明显"],
        reason: "下颌轮廓较清晰、鼻部起伏较明显，适合稍微拉远并使用更长焦段。",
        metrics: FaceMetrics(
            faceAspectRatio: 1.36,
            jawToCheekRatio: 0.86,
            foreheadToCheekRatio: 0.84,
            noseProjection: 0.68,
            midfaceDepth: 0.58,
            eyeSpacingRatio: 0.31,
            yaw: 0.04,
            roll: 0.02,
            detectionConfidence: 0.93
        )
    )
}

struct FaceAnalysisOutcome {
    let recommendation: PortraitRecommendation?
    let status: String
}
