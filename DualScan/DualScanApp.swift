import SwiftUI

@main
struct DualScanApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(app: app)
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @ObservedObject var app: AppState

    var body: some View {
        ZStack {
            switch app.mode {
            case .home:
                HomeView(app: app)
                    .transition(.opacity)
            case .host:
                HostView(app: app)
                    .transition(.opacity)
            case .remote:
                RemoteView(app: app)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: app.mode)
        .alert("提示", isPresented: Binding(
            get: { app.alertMessage != nil },
            set: { newValue in
                if !newValue {
                    app.alertMessage = nil
                }
            }
        )) {
            Button("好", role: .cancel) {
                app.alertMessage = nil
            }
        } message: {
            Text(app.alertMessage ?? "")
        }
    }
}
