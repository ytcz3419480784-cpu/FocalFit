import Foundation

final class RecommendationEngine {
    private var zoomHistory: [Double] = []
    private var heldZoom: Double?

    func reset() {
        zoomHistory.removeAll(keepingCapacity: true)
        heldZoom = nil
    }

    func recommend(
        metrics: FaceMetrics,
        baseFocalLengthMM: Double,
        isFrontCamera: Bool
    ) -> PortraitRecommendation? {
        guard metrics.detectionConfidence >= 0.35 else {
            return nil
        }

        guard abs(metrics.yaw) < 0.62, abs(metrics.roll) < 0.48 else {
            return nil
        }

        let (shape, shapeConfidence) = classify(metrics)
        var focalLength = shape.baseEquivalentFocalLength
        var tags = [shape.displayName]

        if metrics.jawToCheekRatio > 0.82 {
            focalLength += min(3.0, (metrics.jawToCheekRatio - 0.82) * 14)
            tags.append("下颌轮廓清晰")
        }

        if metrics.noseProjection > 0.64 {
            focalLength += min(4.0, (metrics.noseProjection - 0.64) * 12)
            tags.append("鼻部起伏明显")
        } else if metrics.noseProjection < 0.34 {
            focalLength -= 2.0
            tags.append("鼻部起伏柔和")
        }

        if metrics.midfaceDepth < 0.36 {
            focalLength -= 2.0
            tags.append("面中部起伏偏平")
        }

        if shape == .long || metrics.faceAspectRatio > 1.54 {
            focalLength -= 2.0
            tags.append("长宽比偏高")
        }

        if metrics.eyeSpacingRatio > 0.34 {
            tags.append("眼距舒展")
        }

        focalLength = min(85, max(35, focalLength))
        let safeBaseFocal = max(12, baseFocalLengthMM)
        var rawZoom = focalLength / safeBaseFocal

        if isFrontCamera {
            // The front camera is effectively a digital crop. Keep the test range conservative.
            rawZoom = min(3.0, max(1.0, rawZoom))
        } else {
            rawZoom = min(6.0, max(1.0, rawZoom))
        }

        let zoom = stabilize(rawZoom)
        let poseQuality = min(
            1.0,
            max(0.45, 1.0 - abs(metrics.yaw) * 1.15 - abs(metrics.roll) * 0.55)
        )
        let confidence = min(
            0.95,
            max(0.35, shapeConfidence * poseQuality * (0.75 + metrics.detectionConfidence * 0.25))
        )
        let displayFocal = Int((safeBaseFocal * zoom).rounded())
        var uniqueTags: [String] = []
        for tag in tags where !uniqueTags.contains(tag) {
            uniqueTags.append(tag)
        }

        let direction = focalLength >= 55
            ? "建议稍微拉远，使用更长焦段保持五官比例"
            : "建议使用较短焦段，保留面部立体感"

        return PortraitRecommendation(
            zoom: zoom,
            equivalentFocalLengthMM: displayFocal,
            baseFocalLengthMM: safeBaseFocal,
            faceShape: shape,
            shapeConfidence: confidence,
            featureTags: Array(uniqueTags.prefix(4)),
            reason: "\(shape.displayName)，\(direction)。",
            metrics: metrics
        )
    }

    private func classify(_ metrics: FaceMetrics) -> (FaceShape, Double) {
        let aspect = metrics.faceAspectRatio
        let jaw = metrics.jawToCheekRatio
        let forehead = metrics.foreheadToCheekRatio

        if aspect >= 1.56 {
            return (.long, 0.78)
        }

        if jaw >= 0.89 && forehead >= 0.78 {
            return (.square, 0.82)
        }

        if forehead >= 0.93 && jaw <= 0.73 {
            return (.heart, 0.72)
        }

        if forehead <= 0.75 && jaw <= 0.76 {
            return (.diamond, 0.68)
        }

        if aspect <= 1.31 && jaw >= 0.79 {
            return (.round, 0.76)
        }

        if aspect >= 1.30 && aspect < 1.56 && jaw < 0.87 {
            return (.oval, 0.70)
        }

        return (.mixed, 0.55)
    }

    private func stabilize(_ target: Double) -> Double {
        zoomHistory.append(roundToTenth(target))
        if zoomHistory.count > 5 {
            zoomHistory.removeFirst(zoomHistory.count - 5)
        }

        let sorted = zoomHistory.sorted()
        let median = sorted[sorted.count / 2]

        let next: Double
        if let heldZoom {
            let delta = median - heldZoom
            if abs(delta) < 0.15 {
                next = heldZoom
            } else {
                next = roundToTenth(heldZoom + delta * 0.55)
            }
        } else {
            next = roundToTenth(median)
        }

        self.heldZoom = next
        return next
    }

    private func roundToTenth(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
