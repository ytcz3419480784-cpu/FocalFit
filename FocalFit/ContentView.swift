import Foundation
import SwiftUI

struct ContentView: View {
    @StateObject private var camera = CameraSession()
    @State private var showDemo = false
    @Environment(\.scenePhase) private var scenePhase

    private var displayedRecommendation: PortraitRecommendation? {
        camera.recommendation ?? (showDemo ? .demo : nil)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreviewView(
                session: camera.session,
                mirrored: camera.isFrontCamera
            )
            .ignoresSafeArea()

            LinearGradient(
                colors: [
                    .black.opacity(0.62),
                    .clear,
                    .black.opacity(0.18),
                    .black.opacity(0.88)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 24)
                recommendationCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onAppear {
            camera.start()
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .active:
                camera.start()
            case .background:
                camera.stop()
            default:
                break
            }
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("FOCALFIT")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .tracking(2.2)
                    .foregroundStyle(.white.opacity(0.72))

                Text("iPhone 镜头感实验")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }

            Spacer()

            Button {
                showDemo.toggle()
            } label: {
                Text(showDemo ? "关闭示例" : "示例")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(.white.opacity(0.12), in: Capsule())
            }

            Button {
                camera.switchCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.12), in: Circle())
            }
        }
        .foregroundStyle(.white)
    }

    private var recommendationCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(camera.recommendation == nil ? Color.orange : Color.green)
                    .frame(width: 7, height: 7)

                Text(camera.statusText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(2)

                Spacer()

                if let recommendation = displayedRecommendation {
                    Text("判断置信度 \(Int((recommendation.shapeConfidence * 100).rounded()))%")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.52))
                }
            }

            if let recommendation = displayedRecommendation {
                recommendationContent(recommendation)
            } else {
                waitingContent
            }
        }
        .padding(20)
        .background(
            .ultraThinMaterial,
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        }
        .foregroundStyle(.white)
    }

    private func recommendationContent(
        _ recommendation: PortraitRecommendation
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 16) {
                Text(recommendation.oneDecimalZoom)
                    .font(.system(size: 62, weight: .black, design: .rounded))
                    .tracking(-2.5)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 3) {
                    Text("推荐倍率")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))

                    Text("≈ \(recommendation.equivalentFocalLengthMM) mm")
                        .font(.system(size: 22, weight: .bold, design: .rounded))

                    Text("相对 1× 主摄")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(recommendation.featureTags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.10), in: Capsule())
                    }
                }
            }

            Text(recommendation.reason)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.74))
                .fixedSize(horizontal: false, vertical: true)

            Text(metricSummary(recommendation.metrics))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.36))
                .lineLimit(2)

            HStack(spacing: 12) {
                Button {
                    camera.applyZoom(recommendation.zoom)
                } label: {
                    Text("应用此倍率")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .foregroundStyle(.black)
                        .background(
                            LinearGradient(
                                colors: [.white, .white.opacity(0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Capsule()
                        )
                }

                VStack(alignment: .trailing, spacing: 2) {
                    Text("当前")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                    Text(String(format: "%.1f×", camera.appliedZoom))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                }
                .frame(width: 60, alignment: .trailing)
            }

            Text(
                camera.isFrontCamera
                    ? "前置镜头实验：倍率是数字裁切，不会改变五官透视。"
                    : "后置镜头实验：倍率相对 1× 主摄，iPhone 会自动使用合适的原生镜头。"
            )
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.42))
        }
    }

    private var waitingContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.white)

                Text("正在等待一张清晰的正脸")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }

            Text("把脸放在画面中间，保持光线均匀，推荐倍率会在识别稳定后出现。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.60))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func metricSummary(_ metrics: FaceMetrics) -> String {
        String(
            format: "2D代理值  脸长宽 %.2f  下颌/颧 %.2f  额/颧 %.2f  鼻部 %.2f  面中 %.2f",
            metrics.faceAspectRatio,
            metrics.jawToCheekRatio,
            metrics.foreheadToCheekRatio,
            metrics.noseProjection,
            metrics.midfaceDepth
        )
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
