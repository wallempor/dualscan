import SwiftUI

struct RemoteView: View {
    @ObservedObject var app: AppState

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if app.remoteConnectedCount > 0 {
                connectedView
            } else {
                connectView
            }
        }
    }

    // MARK: - 已连接，实时取景

    private var connectedView: some View {
        ZStack {
            if let image = app.remotePreview {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
            } else {
                VStack(spacing: 10) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    Text("等待扫描手机的画面…")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))
                }
            }

            LinearGradient(
                colors: [Color.black.opacity(0.62), Color.clear, Color.black.opacity(0.74)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left") {
                        app.leaveRemote()
                    }
                    Spacer()
                    StatusPill(text: "已连接", connected: true)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Spacer()

                remoteBottomBar
            }
        }
    }

    private var remoteBottomBar: some View {
        VStack(spacing: 14) {
            if !app.remoteNotice.isEmpty {
                ToastCapsule(text: app.remoteNotice)
            }

            HStack {
                VStack(spacing: 2) {
                    Text("\(app.remotePageCount)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("已拍页数")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.65))
                }
                .frame(width: 74)

                Spacer()

                ShutterButton(isBusy: app.remoteProcessing) {
                    app.remoteShutter()
                }

                Spacer()

                VStack(spacing: 2) {
                    Image(systemName: "iphone")
                        .font(.system(size: 20, weight: .medium))
                    Text("遥控中")
                        .font(.system(size: 11))
                }
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 74)
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 未连接，查找扫描手机

    private var connectView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.dsBackground,
                    Color(red: 0.06, green: 0.11, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left") {
                        app.leaveRemote()
                    }
                    Spacer()
                    Text("遥控手机")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Color.clear.frame(width: 42, height: 42)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(Color.dsAccent.opacity(0.14))
                                .frame(width: 86, height: 86)
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.system(size: 34, weight: .semibold))
                                .foregroundColor(.dsAccent)
                        }
                        .padding(.top, 22)

                        Text("查找扫描手机")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(.white)

                        Text("在另一台手机上选择「这台是扫描手机」\n两台手机连同一个 Wi-Fi 或热点")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.62))
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)

                        stateArea
                        foundPeersArea

                        Button {
                            app.refreshRemoteDiscovery()
                        } label: {
                            Label("重新搜索", systemImage: "arrow.clockwise")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.09), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(app.remoteState == .connecting)
                        .opacity(app.remoteState == .connecting ? 0.4 : 1)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 24)
                }

                Text("连接后，这台手机只负责看画面和按快门\n照片保存在扫描手机相册")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.45))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.bottom, 18)
            }
        }
    }

    @ViewBuilder
    private var stateArea: some View {
        switch app.remoteState {
        case .browsing, .idle:
            HStack(spacing: 8) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(0.8)
                Text("正在搜索附近的扫描手机…")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(.top, 6)

        case .connecting:
            HStack(spacing: 8) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(0.8)
                Text("正在连接 \(app.connectingPeerName ?? "扫描手机")…")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(.top, 6)

        case .connected:
            Text("已连接")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.dsAccent)
                .padding(.top, 6)

        case .failed(let message):
            Text(message)
                .font(.system(size: 13))
                .foregroundColor(.orange)
                .multilineTextAlignment(.center)
                .padding(.top, 6)

        case .advertising:
            EmptyView()
        }
    }

    @ViewBuilder
    private var foundPeersArea: some View {
        if app.remoteState != .connecting {
            if app.foundPeers.isEmpty {
                Text("还没有发现扫描手机")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.top, 4)
            } else {
                VStack(spacing: 10) {
                    ForEach(app.foundPeers) { peer in
                        Button {
                            app.connectToPeer(peer)
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(Color.dsAccent.opacity(0.16))
                                        .frame(width: 42, height: 42)
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.dsAccent)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(peer.name)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text("扫描手机")
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.55))
                                }
                                Spacer(minLength: 6)
                                Text("连接")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.dsAccent)
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color.white.opacity(0.07))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 4)
            }
        }
    }
}
