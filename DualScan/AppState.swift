import Photos
import SwiftUI
import UIKit

enum AppMode: Equatable {
    case home
    case host
    case remote
}

final class AppState: ObservableObject {
    @Published var mode: AppMode = .home

    // 扫描端
    @Published var hostConnectedCount = 0
    @Published var cameraRunning = false
    @Published var cameraDenied = false
    @Published var isProcessing = false
    @Published var pageCount = 0
    @Published var notice = ""

    // 遥控端
    @Published var remoteConnectedCount = 0
    @Published var remoteState: PeerState = .idle
    @Published var foundPeers: [DiscoveredPeer] = []
    @Published var connectingPeerName: String?
    @Published var remotePreview: UIImage?
    @Published var remoteProcessing = false
    @Published var remotePageCount = 0
    @Published var remoteNotice = ""

    @Published var alertMessage: String?

    let hostPeer = PeerSession(role: .host)
    let remotePeer = PeerSession(role: .remote)
    let camera = CameraController()

    init() {
        wireCallbacks()
    }

    // MARK: - 模式切换

    func enterHost() {
        guard mode != .host else { return }
        remotePeer.stop()
        resetRemoteMirror()
        resetHostSession()
        mode = .host
        UIApplication.shared.isIdleTimerDisabled = true
        hostPeer.start()
        camera.start()
    }

    func leaveHost() {
        hostPeer.stop()
        camera.stop()
        camera.setPreviewEnabled(false)
        hostConnectedCount = 0
        isProcessing = false
        UIApplication.shared.isIdleTimerDisabled = false
        mode = .home
    }

    func enterRemote() {
        guard mode != .remote else { return }
        hostPeer.stop()
        camera.stop()
        camera.setPreviewEnabled(false)
        resetRemoteMirror()
        mode = .remote
        UIApplication.shared.isIdleTimerDisabled = true
        remotePeer.start()
    }

    func leaveRemote() {
        remotePeer.stop()
        resetRemoteMirror()
        UIApplication.shared.isIdleTimerDisabled = false
        mode = .home
    }

    // MARK: - 扫描端操作

    func requestCapture() {
        guard mode == .host else { return }
        guard !isProcessing, !camera.isCapturing else {
            pushHostState()
            return
        }
        guard !cameraDenied else {
            notice = "没有相机权限，请到系统设置里允许访问相机。"
            pushHostState()
            return
        }

        isProcessing = true
        notice = ""
        pushHostState()
        camera.capturePhoto()
    }

    private func pushHostState() {
        hostPeer.sendCommand([
            "type": "state",
            "processing": isProcessing,
            "pageCount": pageCount,
            "notice": notice
        ])
    }

    private func handleHostCommand(_ command: [String: Any]) {
        guard let type = command["type"] as? String else { return }
        if type == "capture" {
            requestCapture()
        }
    }

    private func handleCameraError(_ message: String) {
        isProcessing = false
        notice = message
        pushHostState()
    }

    private func handleCaptured(_ image: UIImage) {
        saveToPhotoLibrary(image) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success:
                self.pageCount += 1
                self.notice = "第 \(self.pageCount) 页已保存到相册"
            case .failure(let error):
                self.notice = "保存到相册失败：\(error.localizedDescription)"
                self.alertMessage = "保存到相册失败。请到系统设置 → 双机扫描 → 照片，允许“添加照片”后再试。"
            }
            self.isProcessing = false
            self.pushHostState()
        }
    }

    private func saveToPhotoLibrary(_ image: UIImage, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    completion(.failure(Self.makeError("没有相册写入权限")))
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { success, error in
                DispatchQueue.main.async {
                    if success {
                        completion(.success(()))
                    } else {
                        let message = error?.localizedDescription ?? "写入相册失败"
                        completion(.failure(Self.makeError(message)))
                    }
                }
            })
        }
    }

    private static func makeError(_ message: String) -> Error {
        NSError(domain: "DualScan", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    // MARK: - 遥控端操作

    func connectToPeer(_ peer: DiscoveredPeer) {
        guard remoteConnectedCount == 0, remoteState != .connecting else { return }
        connectingPeerName = peer.name
        remoteState = .connecting
        remotePeer.connect(to: peer.peer)
    }

    func refreshRemoteDiscovery() {
        guard remoteConnectedCount == 0, remoteState != .connecting else { return }
        remotePeer.restartDiscovery()
    }

    func remoteShutter() {
        guard remoteConnectedCount > 0, !remoteProcessing else { return }
        remoteProcessing = true
        remoteNotice = ""
        remotePeer.sendCommand(["type": "capture"])
    }

    private func handleRemoteCommand(_ command: [String: Any]) {
        guard let type = command["type"] as? String, type == "state" else { return }
        remoteProcessing = command["processing"] as? Bool ?? false
        remotePageCount = command["pageCount"] as? Int ?? 0
        remoteNotice = command["notice"] as? String ?? ""
    }

    // MARK: - 回调连接

    private func wireCallbacks() {
        camera.onPreviewFrame = { [weak self] jpeg in
            self?.hostPeer.sendPreview(jpeg)
        }
        camera.onPhotoCaptured = { [weak self] image in
            DispatchQueue.main.async {
                self?.handleCaptured(image)
            }
        }
        camera.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.handleCameraError(message)
            }
        }
        camera.onAuthorizationDenied = { [weak self] in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.cameraDenied = true
                self.isProcessing = false
            }
        }
        camera.onRunningChange = { [weak self] running in
            DispatchQueue.main.async {
                self?.cameraRunning = running
            }
        }

        hostPeer.onStateChange = { [weak self] state in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if case .failed(let message) = state {
                    self.alertMessage = message
                }
            }
        }
        hostPeer.onPeerCountChange = { [weak self] count in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.hostConnectedCount = count
                self.camera.setPreviewEnabled(count > 0)
                if count > 0 {
                    self.pushHostState()
                }
            }
        }
        hostPeer.onCommand = { [weak self] command in
            DispatchQueue.main.async {
                self?.handleHostCommand(command)
            }
        }
        hostPeer.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.alertMessage = message
            }
        }

        remotePeer.onStateChange = { [weak self] state in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.remoteState = state
                if state != .connecting {
                    self.connectingPeerName = nil
                }
                if case .failed(let message) = state {
                    self.alertMessage = message
                }
            }
        }
        remotePeer.onFoundPeersChange = { [weak self] peers in
            DispatchQueue.main.async {
                self?.foundPeers = peers
            }
        }
        remotePeer.onPeerCountChange = { [weak self] count in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.remoteConnectedCount = count
                if count > 0 {
                    self.remoteState = .connected
                    self.connectingPeerName = nil
                } else {
                    self.remotePreview = nil
                    self.remoteProcessing = false
                    self.remotePageCount = 0
                    self.remoteNotice = ""
                }
            }
        }
        remotePeer.onPreview = { [weak self] jpeg in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let image = UIImage(data: jpeg) {
                    self.remotePreview = image
                }
            }
        }
        remotePeer.onCommand = { [weak self] command in
            DispatchQueue.main.async {
                self?.handleRemoteCommand(command)
            }
        }
        remotePeer.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.alertMessage = message
            }
        }
    }

    private func resetHostSession() {
        hostConnectedCount = 0
        cameraDenied = false
        isProcessing = false
        pageCount = 0
        notice = ""
    }

    private func resetRemoteMirror() {
        remoteConnectedCount = 0
        remoteState = .idle
        foundPeers = []
        connectingPeerName = nil
        remotePreview = nil
        remoteProcessing = false
        remotePageCount = 0
        remoteNotice = ""
    }
}
