import AVFoundation
import Combine
import CoreMedia
import Foundation
import ImageIO

final class CameraSession: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published private(set) var recommendation: PortraitRecommendation?
    @Published private(set) var statusText = "正在启动相机…"
    @Published private(set) var isFrontCamera = true
    @Published private(set) var baseFocalLengthMM = 24.0
    @Published private(set) var appliedZoom = 1.0
    @Published private(set) var isRunning = false

    private let sessionQueue = DispatchQueue(
        label: "com.example.FocalFit.camera.session"
    )
    private let analysisQueue = DispatchQueue(
        label: "com.example.FocalFit.camera.analysis",
        qos: .userInitiated
    )
    private let stateLock = NSLock()
    private let analyzer = FaceAnalyzer()

    private var videoInput: AVCaptureDeviceInput?
    private var videoOutput: AVCaptureVideoDataOutput?
    private var currentDevice: AVCaptureDevice?
    private var frameCounter = 0
    private var missedFaceFrames = 0

    private var analysisBaseFocalLength = 24.0
    private var analysisIsFrontCamera = true

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startAuthorizedSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else {
                    return
                }
                if granted {
                    self.startAuthorizedSession()
                } else {
                    DispatchQueue.main.async {
                        self.statusText = "请在系统设置中允许相机访问"
                    }
                }
            }
        case .denied, .restricted:
            statusText = "请在系统设置中允许相机访问"
        @unknown default:
            statusText = "无法读取相机权限状态"
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else {
                return
            }
            self.session.stopRunning()
            DispatchQueue.main.async {
                self.isRunning = false
            }
        }
    }

    func switchCamera() {
        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            let nextPosition: AVCaptureDevice.Position = self.readAnalysisState().isFront
                ? .back
                : .front

            if self.session.isRunning {
                self.session.stopRunning()
            }

            self.configure(position: nextPosition)
            self.session.startRunning()

            DispatchQueue.main.async {
                self.isRunning = self.session.isRunning
                self.recommendation = nil
                self.statusText = "已切换摄像头，正在重新识别"
            }
        }
    }

    func applyRecommendation() {
        guard let recommendation else {
            return
        }
        applyZoom(recommendation.zoom)
    }

    func applyZoom(_ zoom: Double) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.currentDevice else {
                return
            }

            do {
                try device.lockForConfiguration()
                let clampedZoom = min(
                    max(CGFloat(zoom), device.minAvailableVideoZoomFactor),
                    device.maxAvailableVideoZoomFactor
                )
                device.videoZoomFactor = clampedZoom
                device.unlockForConfiguration()

                DispatchQueue.main.async {
                    self.appliedZoom = Double(clampedZoom)
                }
            } catch {
                DispatchQueue.main.async {
                    self.statusText = "无法应用该倍率"
                }
            }
        }
    }

    private func startAuthorizedSession() {
        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            if self.videoInput == nil {
                self.configure(position: .front)
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            DispatchQueue.main.async {
                self.isRunning = self.session.isRunning
            }
        }
    }

    private func configure(position: AVCaptureDevice.Position) {
        session.beginConfiguration()

        if session.canSetSessionPreset(.hd1280x720) {
            session.sessionPreset = .hd1280x720
        }

        for input in session.inputs {
            session.removeInput(input)
        }
        for output in session.outputs {
            session.removeOutput(output)
        }

        guard let device = cameraDevice(for: position) else {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.statusText = "没有找到可用的摄像头"
            }
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input) else {
                session.commitConfiguration()
                DispatchQueue.main.async {
                    self.statusText = "无法添加摄像头输入"
                }
                return
            }
            session.addInput(input)
            videoInput = input

            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: analysisQueue)
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                DispatchQueue.main.async {
                    self.statusText = "无法添加视频分析输出"
                }
                return
            }
            session.addOutput(output)
            videoOutput = output
            currentDevice = device

            try device.lockForConfiguration()
            let baseZoom = min(
                max(CGFloat(1.0), device.minAvailableVideoZoomFactor),
                device.maxAvailableVideoZoomFactor
            )
            device.videoZoomFactor = baseZoom
            device.unlockForConfiguration()

            let baseFocal = equivalentFocalLength(for: device)
            updateAnalysisState(
                baseFocalLength: baseFocal,
                isFront: position == .front
            )

            session.commitConfiguration()
            analysisQueue.async { [weak self] in
                self?.analyzer.reset()
            }

            DispatchQueue.main.async {
                self.baseFocalLengthMM = baseFocal
                self.appliedZoom = Double(baseZoom)
                self.isFrontCamera = position == .front
                self.statusText = "请把整张脸放进取景框"
            }
        } catch {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.statusText = "摄像头启动失败：\(error.localizedDescription)"
            }
        }
    }

    private func cameraDevice(
        for position: AVCaptureDevice.Position
    ) -> AVCaptureDevice? {
        let deviceTypes: [AVCaptureDevice.DeviceType]

        if position == .front {
            deviceTypes = [
                .builtInTrueDepthCamera,
                .builtInWideAngleCamera
            ]
        } else {
            deviceTypes = [
                .builtInTripleCamera,
                .builtInDualCamera,
                .builtInDualWideCamera,
                .builtInWideAngleCamera
            ]
        }

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: deviceTypes,
            mediaType: .video,
            position: position
        )

        for deviceType in deviceTypes {
            if let device = discovery.devices.first(where: { $0.deviceType == deviceType }) {
                return device
            }
        }

        return discovery.devices.first
    }

    private func equivalentFocalLength(for device: AVCaptureDevice) -> Double {
        let horizontalFOV = Double(device.activeFormat.videoFieldOfView)
        guard horizontalFOV > 8, horizontalFOV < 150 else {
            return device.position == .front ? 23 : 24
        }

        // 36 mm full-frame horizontal sensor width: f = 18 / tan(HFOV / 2).
        return 18.0 / tan(horizontalFOV * .pi / 360.0)
    }

    private func updateAnalysisState(
        baseFocalLength: Double,
        isFront: Bool
    ) {
        stateLock.lock()
        analysisBaseFocalLength = baseFocalLength
        analysisIsFrontCamera = isFront
        stateLock.unlock()
    }

    private func readAnalysisState() -> (baseFocalLength: Double, isFront: Bool) {
        stateLock.lock()
        let state = (
            baseFocalLength: analysisBaseFocalLength,
            isFront: analysisIsFrontCamera
        )
        stateLock.unlock()
        return state
    }
}

extension CameraSession: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        frameCounter += 1
        guard frameCounter % 3 == 0 else {
            return
        }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }

        let state = readAnalysisState()
        let orientation: CGImagePropertyOrientation = state.isFront
            ? .leftMirrored
            : .right
        let outcome = analyzer.analyze(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            baseFocalLengthMM: state.baseFocalLength,
            isFrontCamera: state.isFront
        )

        if outcome.recommendation != nil {
            missedFaceFrames = 0
        } else {
            missedFaceFrames += 1
            if missedFaceFrames == 8 {
                analyzer.reset()
            }
        }

        let shouldClearRecommendation = missedFaceFrames >= 8

        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            self.statusText = outcome.status

            if let recommendation = outcome.recommendation {
                self.recommendation = recommendation
            } else if shouldClearRecommendation {
                self.recommendation = nil
            }
        }
    }
}
