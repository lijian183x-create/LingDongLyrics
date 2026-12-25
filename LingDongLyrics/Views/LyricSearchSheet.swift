import SwiftUI

struct LyricSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var keyword: String = ""
    @State private var results: [LyricSearchCandidate] = []
    @State private var isSearching: Bool = false

    var body: some View {
        NavigationStack {
            List {
                if isSearching {
                    HStack {
                        Spacer()
                        ProgressView("正在聚合搜索网易云 / QQ 音乐 / LRCLIB...")
                            .padding(.vertical, 24)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else if results.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "text.magnifyingglass")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                        Text("输入歌名或歌手，手动挑选最精准的中文双语歌词")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(results) { item in
                        Button {
                            coordinator.applyManualCandidate(item)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .font(.system(size: 15.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("\(item.artist)\(item.album.isEmpty ? "" : " · \(item.album)")")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(item.source.rawValue)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(badgeColor(for: item.source))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule().fill(badgeColor(for: item.source).opacity(0.18))
                                        )
                                    if item.durationMs > 0 {
                                        let sec = item.durationMs / 1000
                                        Text(String(format: "%d:%02d", sec / 60, sec % 60))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("手动匹配歌词")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $keyword, prompt: "输入歌名、歌手（如 People Pt.2 Agust D）")
            .onSubmit(of: .search) {
                runSearch()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("搜索") { runSearch() }
                        .disabled(keyword.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
                }
            }
            .onAppear {
                if keyword.isEmpty {
                    keyword = "\(coordinator.currentTrack.title) \(coordinator.currentTrack.artist)"
                    runSearch()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func runSearch() {
        let q = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        isSearching = true
        Task {
            let found = await coordinator.searchLyricCandidates(query: q)
            results = found
            isSearching = false
        }
    }

    private func badgeColor(for source: LyricsSource) -> Color {
        switch source {
        case .netease: return Color(hex: "#FF4D5E")
        case .qqMusic: return Color(hex: "#2ECC71")
        case .lrclib: return Color(hex: "#58A6FF")
        case .translated, .demo: return Color.purple
        }
    }
}
