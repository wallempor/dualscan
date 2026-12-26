import SwiftUI

struct HomeView: View {
    @ObservedObject var app: AppState

    var body: some View {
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

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    cards
                    steps
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 34)
                .padding(.bottom, 30)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.dsAccent.opacity(0.16))
                    .frame(width: 58, height: 58)
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundColor(.dsAccent)
            }
            Text("双机扫描")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("一台手机拍照，另一台手机遥控\n拍完自动存进相册，再导入扫描王")
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.62))
                .lineSpacing(4)
        }
    }

    private var cards: some View {
        VStack(spacing: 14) {
            ModeCard(
                icon: "camera.viewfinder",
                title: "这台是扫描手机",
                subtitle: "竖着夹在文件上方；这个 App 自己拍照，拍完再开扫描王导入",
                tint: .dsAccent
            ) {
                app.enterHost()
            }

            ModeCard(
                icon: "dot.radiowaves.left.and.right",
                title: "这台是遥控器",
                subtitle: "找到扫描手机，实时看画面并点快门",
                tint: .dsBlue
            ) {
                app.enterRemote()
            }
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("怎么用")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)

            stepRow(number: "1", text: "扫描手机选「这台是扫描手机」，竖着夹好")
            stepRow(number: "2", text: "遥控手机选「这台是遥控器」，点一下扫描手机的名字")
            stepRow(number: "3", text: "遥控手机看画面点快门，照片自动存进扫描手机相册")
            stepRow(number: "4", text: "全部拍完，在扫描手机打开扫描王，从相册批量导入")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.045))
        )
    }

    private func stepRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.dsBackground)
                .frame(width: 20, height: 20)
                .background(Color.dsAccent, in: Circle())
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.78))
                .multilineTextAlignment(.leading)
                .lineSpacing(2)
            Spacer(minLength: 0)
        }
    }

    private var footer: some View {
        Text("两台手机要连接同一 Wi-Fi，或由扫描手机开热点\n第一次拍照会弹出相册权限，请选择「允许添加照片」")
            .font(.system(size: 12))
            .foregroundColor(.white.opacity(0.5))
            .lineSpacing(4)
    }
}
