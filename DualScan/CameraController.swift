import AVFoundation
import CoreImage
import UIKit

final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.wallempor.dualscan.camera.session")
    private let videoQueue = DispatchQueue(label: "com.wallempor.dualscan.camera.video")
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private var isConfigured = false
    private var previewEnabled = false
    private var lastFrameTime: CFTimeInterval = 0

    @Published var isRunning = false
    @Published var isCapturing = false

    var onPreviewFrame: ((Data) -> Void)?
    var onPhotoCaptured: ((UIImage) -> Void)?
    var onError: ((String) -> Void)?
    var onAuthorizationDenied: (() -> Void)?
    var onRunningChange: ((Bool) -> Void)?

    func start() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if granted {
                        self.startSession()
                    } else {
                        self.onAuthorizationDenied?()
                    }
                }
            }
        default:
            onAuthorizationDenied?()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async {
                self.updateRunning(false)
            }
        }
    }

    func setPreviewEnabled(_ enabled: Bool) {
        videoQueue.async { [weak self] in
            guard let self = self else { return }
            self.previewEnabled = enabled
            if !enabled {
                self.lastFrameTime = 0
            }
        }
    }

    func capturePhoto() {
        guard !isCapturing else { return }
        isCapturing = true

        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard self.isConfigured, self.session.isRunning else {
                DispatchQueue.main.async {
                    self.isCapturing = false
                    self.onError?("相机还没准备好，请稍等一下再按快门。")
                }
                return
            }

            if let connection = self.photoOutput.connection(with: .video),
               connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }

            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            settings.flashMode = .off
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if !self.isConfigured {
                let configured = self.configureSession()
                self.isConfigured = configured
                if !configured {
                    DispatchQueue.main.async {
                        self.onError?("相机初始化失败，请退出 App 后重新打开再试。")
                    }
                    return
                }
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async {
                self.updateRunning(true)
            }
        }
    }

    private func configureSession() -> Bool {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video) else {
            return false
        }
        guard let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            return false
        }
        session.addInput(input)

        guard session.canAddOutput(photoOutput) else { return false }
        session.addOutput(photoOutput)
        if let connection = photoOutput.connection(with: .video),
           connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
        ]
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(videoOutput) else { return false }
        session.addOutput(videoOutput)

        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
                }
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = CGPoint(x: 0.5, y: 0.5)
                }
            }
            device.unlockForConfiguration()
        } catch {
            // 保持默认对焦和曝光即可。
        }

        return true
    }

    private func updateRunning(_ running: Bool) {
        if isRunning != running {
            isRunning = running
        }
        onRunningChange?(running)
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard previewEnabled,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let now = CACurrentMediaTime()
        guard now - lastFrameTime >= 0.15 else { return }
        lastFrameTime = now

        // 后置摄像头竖屏取景：传感器原始缓冲需要顺时针旋转 90°。
        var image = CIImage(cvPixelBuffer: pixelBuffer).oriented(.right)
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return }

        let maxSide: CGFloat = 640
        let scale = min(1.0, maxSide / max(extent.width, extent.height))
        if scale < 1.0 {
            image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }

        guard let cgImage = ciContext.createCGImage(image, from: image.extent) else { return }
        let uiImage = UIImage(cgImage: cgImage)
        guard var jpeg = uiImage.jpegData(compressionQuality: 0.42) else { return }

        if jpeg.count > 60000 {
            guard let smaller = uiImage.jpegData(compressionQuality: 0.24) else { return }
            jpeg = smaller
        }
        guard jpeg.count <= 60000 else { return }

        onPreviewFrame?(jpeg)
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            DispatchQueue.main.async {
                self.isCapturing = false
                self.onError?("拍照失败：\(error.localizedDescription)")
            }
            return
        }

        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            DispatchQueue.main.async {
                self.isCapturing = false
                self.onError?("读取照片数据失败，请再试一次。")
            }
            return
        }

        let normalized = image.normalizedUp()
        DispatchQueue.main.async {
            self.isCapturing = false
            self.onPhotoCaptured?(normalized)
        }
    }
}
