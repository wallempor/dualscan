import SwiftUI
import UIKit

struct HostView: View {
    @ObservedObject var app: AppState

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreviewView(session: app.camera.session)
                .ignoresSafeArea()
            LinearGradient(
                colors: [Color.black.opacity(0.62), Color.clear, Color.black.opacity(0.74)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer()
                if app.cameraDenied {
                    permissionView
                } else {
                    bottomBar
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            RoundIconButton(systemName: "chevron.left") {
                app.leaveHost()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("扫描手机")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                Text("用另一台手机遥控拍照")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.65))
            }
            Spacer(minLength: 4)
            StatusPill(
                text: app.hostConnectedCount > 0 ? "遥控端已连接" : "等待遥控端连接",
                connected: app.hostConnectedCount > 0
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            if !app.notice.isEmpty {
                ToastCapsule(text: app.notice)
            }

            HStack {
                VStack(spacing: 2) {
                    Text("\(app.pageCount)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("已拍页数")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.65))
                }
                .frame(width: 74)

                Spacer()

                ShutterButton(isBusy: app.isProcessing || app.camera.isCapturing || !app.cameraRunning) {
                    app.requestCapture()
                }

                Spacer()

                VStack(spacing: 2) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 20, weight: .medium))
                    Text("存相册")
                        .font(.system(size: 11))
                }
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 74)
            }
            .padding(.horizontal, 12)

            Text("照片会自动保存到本机相册；拍完后打开扫描王批量导入")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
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

    private var permissionView: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.fill")
                .font(.system(size: 40))
                .foregroundColor(.white.opacity(0.82))
            Text("需要相机权限")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
            Text("请到系统设置里允许“双机扫描”访问相机。")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(Color.dsAccent, in: Capsule())
            .foregroundColor(.dsBackground)
        }
        .padding(.bottom, 96)
    }
}
