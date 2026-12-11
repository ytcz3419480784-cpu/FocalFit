import CoreGraphics
import CoreVideo
import ImageIO
import Vision

final class FaceAnalyzer {
    private let request = VNDetectFaceLandmarksRequest()
    private let recommendationEngine = RecommendationEngine()

    func reset() {
        recommendationEngine.reset()
    }

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        baseFocalLengthMM: Double,
        isFrontCamera: Bool
    ) -> FaceAnalysisOutcome {
        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return FaceAnalysisOutcome(
                recommendation: nil,
                status: "视觉分析暂时不可用"
            )
        }

        guard
            let faces = request.results,
            let face = faces.max(by: { area(of: $0.boundingBox) < area(of: $1.boundingBox) })
        else {
            return FaceAnalysisOutcome(
                recommendation: nil,
                status: "请把整张脸放进取景框"
            )
        }

        guard
            let landmarks = face.landmarks,
            let contour = landmarks.faceContour,
            contour.normalizedPoints.count > 4
        else {
            return FaceAnalysisOutcome(
                recommendation: nil,
                status: "正在等待清晰的人脸轮廓"
            )
        }

        let yaw = face.yaw?.doubleValue ?? 0
        let roll = face.roll?.doubleValue ?? 0

        guard abs(yaw) < 0.62, abs(roll) < 0.48 else {
            return FaceAnalysisOutcome(
                recommendation: nil,
                status: "请正对镜头，减少侧脸和倾斜"
            )
        }

        let imageWidth = CVPixelBufferGetWidth(pixelBuffer)
        let imageHeight = CVPixelBufferGetHeight(pixelBuffer)
        let orientedSize = orientedPixelSize(
            width: imageWidth,
            height: imageHeight,
            orientation: orientation
        )

        let faceWidthPixels = max(
            1,
            face.boundingBox.width * orientedSize.width
        )
        let faceHeightPixels = max(
            1,
            face.boundingBox.height * orientedSize.height
        )
        let faceAspectRatio = Double(faceHeightPixels / faceWidthPixels)

        let contourPoints = contour.normalizedPoints.map {
            CGPoint(x: $0.x, y: 1 - $0.y)
        }
        let widths = contourWidths(contourPoints)
        let cheekWidth = max(widths.cheek, 0.25)
        let jawToCheekRatio = clamped(widths.jaw / cheekWidth, 0, 1.25)

        let upperFaceWidth = width(
            of: [
                landmarks.leftEyebrow,
                landmarks.rightEyebrow,
                landmarks.leftEye,
                landmarks.rightEye
            ]
        ) * 1.12
        let foreheadToCheekRatio = clamped(upperFaceWidth / cheekWidth, 0, 1.25)

        let noseWidth = width(of: [landmarks.nose])
        let noseLength = height(of: [landmarks.noseCrest])
        let noseProjection = clamped(
            0.12 + noseLength * 1.55 + noseWidth * 0.65,
            0,
            1
        )
        let midfaceDepth = clamped(
            0.20 + noseProjection * 0.62 + (0.24 - noseWidth) * 0.70,
            0,
            1
        )

        let eyeSpacingRatio = eyeSpacing(
            landmarks: landmarks,
            contourWidth: cheekWidth
        )
        let poseQuality = min(
            1.0,
            max(0.35, 1 - abs(yaw) * 1.15 - abs(roll) * 0.55)
        )
        let detectionConfidence = min(
            1.0,
            max(0.0, Double(face.confidence) * poseQuality)
        )

        let metrics = FaceMetrics(
            faceAspectRatio: faceAspectRatio,
            jawToCheekRatio: jawToCheekRatio,
            foreheadToCheekRatio: foreheadToCheekRatio,
            noseProjection: noseProjection,
            midfaceDepth: midfaceDepth,
            eyeSpacingRatio: eyeSpacingRatio,
            yaw: yaw,
            roll: roll,
            detectionConfidence: detectionConfidence
        )

        guard let recommendation = recommendationEngine.recommend(
            metrics: metrics,
            baseFocalLengthMM: baseFocalLengthMM,
            isFrontCamera: isFrontCamera
        ) else {
            return FaceAnalysisOutcome(
                recommendation: nil,
                status: "请保持人脸稳定并正对镜头"
            )
        }

        return FaceAnalysisOutcome(
            recommendation: recommendation,
            status: "人脸已锁定 · 保持当前角度"
        )
    }

    private func contourWidths(_ points: [CGPoint]) -> (jaw: Double, cheek: Double) {
        let jawPoints = points.filter { $0.y >= 0.58 && $0.y <= 0.96 }
        let cheekPoints = points.filter { $0.y >= 0.25 && $0.y < 0.58 }

        let jawWidth = spanX(jawPoints.isEmpty ? points : jawPoints)
        let cheekWidth = spanX(cheekPoints.isEmpty ? points : cheekPoints)
        return (jawWidth, cheekWidth)
    }

    private func width(of regions: [VNFaceLandmarkRegion2D?]) -> Double {
        let points = regions
            .compactMap { $0?.normalizedPoints }
            .flatMap { $0 }
        return spanX(points)
    }

    private func height(of regions: [VNFaceLandmarkRegion2D?]) -> Double {
        let points = regions
            .compactMap { $0?.normalizedPoints }
            .flatMap { $0 }
        guard let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else {
            return 0
        }
        return Double(maxY - minY)
    }

    private func spanX(_ points: [CGPoint]) -> Double {
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max() else {
            return 0
        }
        return Double(maxX - minX)
    }

    private func eyeSpacing(
        landmarks: VNFaceLandmarks2D,
        contourWidth: Double
    ) -> Double {
        let leftCenter = center(of: landmarks.leftPupil) ?? center(of: landmarks.leftEye)
        let rightCenter = center(of: landmarks.rightPupil) ?? center(of: landmarks.rightEye)
        guard let leftCenter, let rightCenter else {
            return 0.30
        }
        return clamped(abs(Double(leftCenter.x - rightCenter.x)) / max(contourWidth, 0.25), 0, 1)
    }

    private func center(of region: VNFaceLandmarkRegion2D?) -> CGPoint? {
        guard let points = region?.normalizedPoints, !points.isEmpty else {
            return nil
        }
        let x = points.reduce(CGFloat.zero) { $0 + $1.x } / CGFloat(points.count)
        let y = points.reduce(CGFloat.zero) { $0 + $1.y } / CGFloat(points.count)
        return CGPoint(x: x, y: y)
    }

    private func orientedPixelSize(
        width: Int,
        height: Int,
        orientation: CGImagePropertyOrientation
    ) -> CGSize {
        switch orientation {
        case .left, .right, .leftMirrored, .rightMirrored:
            return CGSize(width: CGFloat(height), height: CGFloat(width))
        default:
            return CGSize(width: CGFloat(width), height: CGFloat(height))
        }
    }

    private func area(of rect: CGRect) -> CGFloat {
        rect.width * rect.height
    }

    private func clamped(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(upper, max(lower, value))
    }
}
