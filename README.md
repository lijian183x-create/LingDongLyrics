# 灵动歌词（LingDongLyrics）— Spotify 简体中文双语歌词 iOS App

专为 **Spotify Premium + SideStore 自签** 打造的原生 iOS SwiftUI 应用，支持灵动岛实时活动、锁屏渐变双语歌词、桌面/CarPlay/StandBy 黑胶唱片小组件，以及画中画悬浮双语歌词。

## 核心功能

- **多源简体中文双语歌词**：自动按优先级匹配 **网易云音乐（原词 + `tlyric` 中文翻译） → QQ 音乐 → LRCLIB**，自动繁转简，缺失中文译文时支持自动翻译补全。
- **灵动岛 / 锁屏 / CarPlay / Apple Watch 实时活动（Live Activities）**：根据专辑封面自动提取渐变背景，内置后台混音静默保活（不打断、不压低 Spotify 音乐）。
- **黑胶唱片小组件（WidgetKit）**：支持桌面中号/大号、StandBy 待机显示与 iOS 26 CarPlay 小组件，支持直接上一首 / 暂停播放 / 下一首控制。
- **全屏沉浸式双语歌词 + 画中画（PiP）悬浮歌词**：点击任意歌词行跳转 Spotify 进度，支持 ±5 秒时间轴微调与手动换源。
- **SideStore 自签深度适配**：自动识别 SideStore / AltStore 重签后的 `ALTAppGroups` 共享容器，避免小组件读取失败或闪退。

## 手机端 3 步使用（全程无需电脑）

### 1. SideStore 安装 IPA
1. 在 GitHub Releases 页面下载 `LingDongLyrics.ipa`
2. 打开 **SideStore** → 点击 `+` 导入 `LingDongLyrics.ipa`
3. 若提示包含 App Extensions（小组件/灵动岛扩展），请选择 **保留扩展（Keep Extensions）**

### 2. 获取 Spotify Client ID（仅需 1 分钟）
1. 在 iPhone Safari 打开 [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) 并登录你的 **Spotify Premium** 账号
2. 点击 **Create app**：
   - App name / description 随意填写（如 `LingDongLyrics`）
   - **Redirect URIs** 填入：`lingdonglyrics://callback`
   - 勾选 **Web API** 并保存
3. 进入刚创建的 App → **Settings** → 复制 **Client ID**

### 3. 授权并开启灵动歌词
1. 打开 **灵动歌词** → 右上角齿轮 **设置**
2. 粘贴 Client ID → 点击 **授权登录 Spotify**
3. 返回主界面打开 **实时活动** 开关，播放 Spotify 即可实时看到简体中文双语歌词！
