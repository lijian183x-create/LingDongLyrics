import SwiftUI

struct CarPlayGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    guideStep(
                        number: "1",
                        title: "开启灵动歌词「实时活动」",
                        detail: "在主界面打开「实时活动」开关，并确保在 iPhone 系统「设置 → 灵动歌词 → 实时活动」中已允许显示。"
                    )
                    guideStep(
                        number: "2",
                        title: "iOS 26 CarPlay 实时活动显示",
                        detail: "连接车载 CarPlay 后，进入车机上的「设置」确保已开启「实时活动」，播放 Spotify 歌曲时双语歌词卡片将自动出现在 CarPlay 仪表盘。"
                    )
                    guideStep(
                        number: "3",
                        title: "添加 CarPlay 黑胶歌词小组件",
                        detail: "在 iPhone 打开「设置 → 通用 → CarPlay 车载 → 选择你的车辆 → 小组件」，添加「灵动歌词」小组件，即可常驻车载屏幕显示双语歌词。"
                    )
                    guideStep(
                        number: "4",
                        title: "Apple Watch & 待机显示（StandBy）",
                        detail: "灵动歌词的实时活动会自动同步到配对的 Apple Watch 智能叠放；横屏充电进入 StandBy 待机显示时，也可添加黑胶歌词小组件。"
                    )
                }
                .padding(20)
            }
            .navigationTitle("在 CarPlay 上显示歌词")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("知道了") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct HelpAndSetupGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onOpenSettings: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    guideStep(
                        number: "1",
                        title: "SideStore 安装注意事项",
                        detail: "通过 SideStore 导入 IPA 时，会占用 2 个 App ID（主程序 + 小组件/灵动岛扩展）。弹出询问是否移除 Extensions 时，请务必选择「保留扩展（Keep App Extensions）」，否则无法使用灵动岛与小组件。"
                    )
                    guideStep(
                        number: "2",
                        title: "手机 1 分钟获取 Spotify Client ID",
                        detail: "在 Safari 打开 developer.spotify.com/dashboard 登录你的 Spotify Premium 账号 → 点击 Create app → 名称随意 → Redirect URIs 填入 lingdonglyrics://callback → 勾选 Web API → 保存后在 Settings 复制 Client ID。"
                    )
                    guideStep(
                        number: "3",
                        title: "一键授权并开启双语中文歌词",
                        detail: "将 Client ID 粘贴到本 App「设置」页并点击「授权登录 Spotify」。之后播放任意英文/韩文/日文歌曲，会自动从网易云音乐、QQ 音乐、LRCLIB 匹配简体中文翻译，缺失译文还会自动翻译补全。"
                    )
                    guideStep(
                        number: "4",
                        title: "画中画悬浮歌词（免扩展备选）",
                        detail: "如果想边刷小红书/微信边在屏幕上方看双语歌词，直接点主界面底部的「画中画悬浮双语歌词」即可置顶悬浮显示。"
                    )

                    Button {
                        onOpenSettings()
                    } label: {
                        Text("前往设置连接 Spotify")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color(red: 0.11, green: 0.84, blue: 0.48))
                            )
                    }
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .navigationTitle("使用与配置指南")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private func guideStep(number: String, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: 14) {
        ZStack {
            Circle()
                .fill(Color(hex: "#1E66C8"))
                .frame(width: 28, height: 28)
            Text(number)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
        }
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            Text(detail)
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(white: 0.10))
    )
}
