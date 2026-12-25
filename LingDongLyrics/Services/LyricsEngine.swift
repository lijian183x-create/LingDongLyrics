import Foundation

struct LyricsFetchResult {
    let lines: [LyricLine]
    let source: LyricsSource
    let matchedTitle: String
}

final class LyricsEngine {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    // MARK: - Automatic Best Bilingual Match

    func fetchBestLyrics(
        for track: TrackInfo,
        convertToSimplified: Bool,
        autoTranslate: Bool
    ) async -> LyricsFetchResult? {
        // 1. Try NetEase Cloud Music first (best Chinese translations `tlyric`)
        if let netease = await fetchFromNetEase(track: track, convertToSimplified: convertToSimplified) {
            if hasChineseContent(netease.lines) || !autoTranslate {
                return netease
            }
            let translated = await attachAutoTranslation(
                lines: netease.lines,
                convertToSimplified: convertToSimplified
            )
            return LyricsFetchResult(lines: translated, source: netease.source, matchedTitle: netease.matchedTitle)
        }

        // 2. Try QQ Music (second strongest Chinese bilingual source)
        if let qq = await fetchFromQQMusic(track: track, convertToSimplified: convertToSimplified) {
            if hasChineseContent(qq.lines) || !autoTranslate {
                return qq
            }
            let translated = await attachAutoTranslation(
                lines: qq.lines,
                convertToSimplified: convertToSimplified
            )
            return LyricsFetchResult(lines: translated, source: qq.source, matchedTitle: qq.matchedTitle)
        }

        // 3. Fallback to LRCLIB + automatic Simplified Chinese translation
        if let lrclib = await fetchFromLRCLIB(track: track, convertToSimplified: convertToSimplified) {
            if hasChineseContent(lrclib.lines) || !autoTranslate {
                return lrclib
            }
            let translated = await attachAutoTranslation(
                lines: lrclib.lines,
                convertToSimplified: convertToSimplified
            )
            return LyricsFetchResult(lines: translated, source: .translated, matchedTitle: lrclib.matchedTitle)
        }

        return nil
    }

    // MARK: - Manual Multi-Source Search

    func searchCandidates(query: String) async -> [LyricSearchCandidate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        async let neteaseResults = searchNetEase(keyword: trimmed, limit: 8)
        async let qqResults = searchQQMusic(keyword: trimmed, limit: 6)
        async let lrclibResults = searchLRCLIB(keyword: trimmed)

        let combined = await (neteaseResults + qqResults + lrclibResults)
        return combined
    }

    func loadLyrics(
        for candidate: LyricSearchCandidate,
        convertToSimplified: Bool,
        autoTranslate: Bool
    ) async -> LyricsFetchResult? {
        switch candidate.source {
        case .netease:
            guard let songID = Int(candidate.id) else { return nil }
            guard let pair = await fetchNetEaseLyricPayload(songID: songID) else { return nil }
            var lines = LRCParser.merge(
                originalLRC: pair.lrc,
                translatedLRC: pair.tlyric,
                romajiLRC: pair.romalrc,
                convertToSimplified: convertToSimplified
            )
            if autoTranslate && !hasChineseContent(lines) {
                lines = await attachAutoTranslation(lines: lines, convertToSimplified: convertToSimplified)
            }
            guard !lines.isEmpty else { return nil }
            return LyricsFetchResult(lines: lines, source: .netease, matchedTitle: "\(candidate.title) - \(candidate.artist)")

        case .qqMusic:
            guard let mid = candidate.songMid else { return nil }
            guard let pair = await fetchQQLyricPayload(songMid: mid) else { return nil }
            var lines = LRCParser.merge(
                originalLRC: pair.lrc,
                translatedLRC: pair.tlyric,
                convertToSimplified: convertToSimplified
            )
            if autoTranslate && !hasChineseContent(lines) {
                lines = await attachAutoTranslation(lines: lines, convertToSimplified: convertToSimplified)
            }
            guard !lines.isEmpty else { return nil }
            return LyricsFetchResult(lines: lines, source: .qqMusic, matchedTitle: "\(candidate.title) - \(candidate.artist)")

        case .lrclib, .translated, .demo:
            guard let synced = candidate.syncedLRC else { return nil }
            var lines = LRCParser.merge(
                originalLRC: synced,
                translatedLRC: candidate.translatedLRC,
                convertToSimplified: convertToSimplified
            )
            if autoTranslate && !hasChineseContent(lines) {
                lines = await attachAutoTranslation(lines: lines, convertToSimplified: convertToSimplified)
            }
            guard !lines.isEmpty else { return nil }
            return LyricsFetchResult(lines: lines, source: .lrclib, matchedTitle: "\(candidate.title) - \(candidate.artist)")
        }
    }

    // MARK: - NetEase Cloud Music

    private func fetchFromNetEase(track: TrackInfo, convertToSimplified: Bool) async -> LyricsFetchResult? {
        let cleanedTitle = cleanTrackTitle(track.title)
        let primaryArtist = track.artist.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? track.artist
        let queries = [
            "\(track.title) \(primaryArtist)",
            "\(cleanedTitle) \(primaryArtist)",
            cleanedTitle
        ]

        var bestCandidate: LyricSearchCandidate?
        var bestScore = -1.0

        for q in queries {
            let candidates = await searchNetEase(keyword: q, limit: 8)
            for candidate in candidates {
                let s = scoreCandidate(candidate, against: track)
                if s > bestScore {
                    bestScore = s
                    bestCandidate = candidate
                }
            }
            if bestScore >= 70 { break }
        }

        guard let match = bestCandidate,
              bestScore >= 25,
              let songID = Int(match.id),
              let payload = await fetchNetEaseLyricPayload(songID: songID) else {
            return nil
        }

        let lines = LRCParser.merge(
            originalLRC: payload.lrc,
            translatedLRC: payload.tlyric,
            romajiLRC: payload.romalrc,
            convertToSimplified: convertToSimplified
        )
        guard !lines.isEmpty else { return nil }
        return LyricsFetchResult(
            lines: lines,
            source: .netease,
            matchedTitle: "\(match.title) - \(match.artist)"
        )
    }

    private func searchNetEase(keyword: String, limit: Int) async -> [LyricSearchCandidate] {
        var components = URLComponents(string: "https://music.163.com/api/cloudsearch/pc")!
        components.queryItems = [
            URLQueryItem(name: "s", value: keyword),
            URLQueryItem(name: "type", value: "1"),
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "offset", value: "0")
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        guard let (data, _) = try? await session.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = json["result"] as? [String: Any],
              let songs = result["songs"] as? [[String: Any]] else {
            return await searchNetEaseFallback(keyword: keyword, limit: limit)
        }

        return songs.compactMap { song in
            guard let id = song["id"] as? Int,
                  let name = song["name"] as? String else { return nil }
            let artistsArr = (song["ar"] as? [[String: Any]]) ?? (song["artists"] as? [[String: Any]]) ?? []
            let artistName = artistsArr.compactMap { $0["name"] as? String }.joined(separator: ", ")
            let albumDict = (song["al"] as? [String: Any]) ?? (song["album"] as? [String: Any])
            let albumName = albumDict?["name"] as? String ?? ""
            let duration = (song["dt"] as? Int) ?? (song["duration"] as? Int) ?? 0
            return LyricSearchCandidate(
                id: "\(id)",
                title: name,
                artist: artistName,
                album: albumName,
                durationMs: duration,
                source: .netease
            )
        }
    }

    private func searchNetEaseFallback(keyword: String, limit: Int) async -> [LyricSearchCandidate] {
        var components = URLComponents(string: "https://music.163.com/api/search/get/web")!
        components.queryItems = [
            URLQueryItem(name: "s", value: keyword),
            URLQueryItem(name: "type", value: "1"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
        guard let (data, _) = try? await session.data(for: req),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = json["result"] as? [String: Any],
              let songs = result["songs"] as? [[String: Any]] else {
            return []
        }
        return songs.compactMap { song in
            guard let id = song["id"] as? Int,
                  let name = song["name"] as? String else { return nil }
            let artistsArr = song["artists"] as? [[String: Any]] ?? []
            let artistName = artistsArr.compactMap { $0["name"] as? String }.joined(separator: ", ")
            let albumName = (song["album"] as? [String: Any])?["name"] as? String ?? ""
            let duration = song["duration"] as? Int ?? 0
            return LyricSearchCandidate(
                id: "\(id)",
                title: name,
                artist: artistName,
                album: albumName,
                durationMs: duration,
                source: .netease
            )
        }
    }

    private func fetchNetEaseLyricPayload(songID: Int) async -> (lrc: String, tlyric: String?, romalrc: String?)? {
        guard let url = URL(string: "https://music.163.com/api/song/lyric?id=\(songID)&lv=1&tv=1&rv=1") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        guard let (data, _) = try? await session.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let lrc = (json["lrc"] as? [String: Any])?["lyric"] as? String ?? ""
        guard !lrc.isEmpty else { return nil }
        let tlyric = (json["tlyric"] as? [String: Any])?["lyric"] as? String
        let romalrc = (json["romalrc"] as? [String: Any])?["lyric"] as? String
        return (lrc, tlyric, romalrc)
    }

    // MARK: - QQ Music

    private func fetchFromQQMusic(track: TrackInfo, convertToSimplified: Bool) async -> LyricsFetchResult? {
        let primaryArtist = track.artist.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? track.artist
        let candidates = await searchQQMusic(keyword: "\(cleanTrackTitle(track.title)) \(primaryArtist)", limit: 6)

        guard let best = candidates.max(by: { scoreCandidate($0, against: track) < scoreCandidate($1, against: track) }),
              scoreCandidate(best, against: track) >= 25,
              let mid = best.songMid,
              let payload = await fetchQQLyricPayload(songMid: mid) else {
            return nil
        }

        let lines = LRCParser.merge(
            originalLRC: payload.lrc,
            translatedLRC: payload.tlyric,
            convertToSimplified: convertToSimplified
        )
        guard !lines.isEmpty else { return nil }
        return LyricsFetchResult(
            lines: lines,
            source: .qqMusic,
            matchedTitle: "\(best.title) - \(best.artist)"
        )
    }

    private func searchQQMusic(keyword: String, limit: Int) async -> [LyricSearchCandidate] {
        var components = URLComponents(string: "https://c.y.qq.com/soso/fcgi-bin/client_search_cp")!
        components.queryItems = [
            URLQueryItem(name: "w", value: keyword),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "p", value: "1"),
            URLQueryItem(name: "n", value: "\(limit)"),
            URLQueryItem(name: "cr", value: "1")
        ]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.setValue("https://y.qq.com/", forHTTPHeaderField: "Referer")

        guard let (data, _) = try? await session.data(for: req),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataDict = json["data"] as? [String: Any],
              let songDict = dataDict["song"] as? [String: Any],
              let list = songDict["list"] as? [[String: Any]] else {
            return []
        }

        return list.compactMap { item in
            guard let mid = item["songmid"] as? String,
                  let name = item["songname"] as? String else { return nil }
            let singers = item["singer"] as? [[String: Any]] ?? []
            let artistName = singers.compactMap { $0["name"] as? String }.joined(separator: ", ")
            let albumName = item["albumname"] as? String ?? ""
            let intervalSec = item["interval"] as? Int ?? 0
            return LyricSearchCandidate(
                id: "qq_\(mid)",
                title: name,
                artist: artistName,
                album: albumName,
                durationMs: intervalSec * 1000,
                source: .qqMusic,
                songMid: mid
            )
        }
    }

    private func fetchQQLyricPayload(songMid: String) async -> (lrc: String, tlyric: String?)? {
        var components = URLComponents(string: "https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg")!
        components.queryItems = [
            URLQueryItem(name: "songmid", value: songMid),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "nobase64", value: "1")
        ]
        guard let url = components.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("https://y.qq.com/", forHTTPHeaderField: "Referer")

        guard let (data, _) = try? await session.data(for: req),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let rawLrc = json["lyric"] as? String ?? ""
        let lrc = decodeMaybeBase64(rawLrc)
        guard !lrc.isEmpty else { return nil }
        let rawTrans = json["trans"] as? String
        let trans = rawTrans.map { decodeMaybeBase64($0) }
        return (lrc, trans?.isEmpty == false ? trans : nil)
    }

    private func decodeMaybeBase64(_ str: String) -> String {
        if str.contains("[") && str.contains("]") {
            return LRCParser.decodeHTMLEntities(str)
        }
        if let decodedData = Data(base64Encoded: str),
           let decodedString = String(data: decodedData, encoding: .utf8) {
            return LRCParser.decodeHTMLEntities(decodedString)
        }
        return LRCParser.decodeHTMLEntities(str)
    }

    // MARK: - LRCLIB Fallback

    private func fetchFromLRCLIB(track: TrackInfo, convertToSimplified: Bool) async -> LyricsFetchResult? {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "album_name", value: track.album),
            URLQueryItem(name: "duration", value: "\(track.durationMs / 1000)")
        ]
        if let url = components.url {
            var req = URLRequest(url: url)
            req.setValue("LingDongLyrics/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               http.statusCode == 200,
               let dto = try? JSONDecoder().decode(LRCLIBItemDTO.self, from: data),
               let synced = dto.syncedLyrics, !synced.isEmpty {
                let lines = LRCParser.merge(
                    originalLRC: synced,
                    translatedLRC: nil,
                    convertToSimplified: convertToSimplified
                )
                if !lines.isEmpty {
                    return LyricsFetchResult(
                        lines: lines,
                        source: .lrclib,
                        matchedTitle: "\(dto.trackName ?? track.title) - \(dto.artistName ?? track.artist)"
                    )
                }
            }
        }

        let candidates = await searchLRCLIB(keyword: "\(cleanTrackTitle(track.title)) \(track.artist)")
        guard let best = candidates.first(where: { $0.syncedLRC?.isEmpty == false }),
              let synced = best.syncedLRC else {
            return nil
        }
        let lines = LRCParser.merge(
            originalLRC: synced,
            translatedLRC: nil,
            convertToSimplified: convertToSimplified
        )
        guard !lines.isEmpty else { return nil }
        return LyricsFetchResult(
            lines: lines,
            source: .lrclib,
            matchedTitle: "\(best.title) - \(best.artist)"
        )
    }

    private func searchLRCLIB(keyword: String) async -> [LyricSearchCandidate] {
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [URLQueryItem(name: "q", value: keyword)]
        guard let url = components.url else { return [] }
        var req = URLRequest(url: url)
        req.setValue("LingDongLyrics/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, _) = try? await session.data(for: req),
              let items = try? JSONDecoder().decode([LRCLIBItemDTO].self, from: data) else {
            return []
        }

        return items.prefix(6).compactMap { item in
            guard let synced = item.syncedLyrics, !synced.isEmpty else { return nil }
            return LyricSearchCandidate(
                id: "lrclib_\(item.id)",
                title: item.trackName ?? keyword,
                artist: item.artistName ?? "",
                album: item.albumName ?? "",
                durationMs: Int((item.duration ?? 0) * 1000),
                source: .lrclib,
                syncedLRC: synced
            )
        }
    }

    // MARK: - Auto Translation to Simplified Chinese

    func attachAutoTranslation(
        lines: [LyricLine],
        convertToSimplified: Bool
    ) async -> [LyricLine] {
        guard !lines.isEmpty else { return lines }

        var updated = lines
        let indicesToTranslate = lines.enumerated().compactMap { index, line -> Int? in
            if let existing = line.translation, !existing.isEmpty { return nil }
            if LRCParser.containsChinese(line.original) { return nil }
            if line.original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
            return index
        }

        guard !indicesToTranslate.isEmpty else { return lines }

        let chunkSize = 20
        for start in stride(from: 0, to: indicesToTranslate.count, by: chunkSize) {
            let end = min(start + chunkSize, indicesToTranslate.count)
            let batchIndices = Array(indicesToTranslate[start..<end])
            let joined = batchIndices.map { lines[$0].original }.joined(separator: "\n")

            if let translatedText = await translateBatchToChinese(joined) {
                let translatedLines = translatedText.components(separatedBy: "\n")
                for (offset, targetIndex) in batchIndices.enumerated() where offset < translatedLines.count {
                    let candidate = translatedLines[offset].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !candidate.isEmpty && candidate.lowercased() != updated[targetIndex].original.lowercased() {
                        updated[targetIndex].translation = LRCParser.maybeSimplify(
                            candidate,
                            enabled: convertToSimplified
                        )
                    }
                }
            }
        }

        return updated
    }

    private func translateBatchToChinese(_ text: String) async -> String? {
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        components.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "auto"),
            URLQueryItem(name: "tl", value: "zh-CN"),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = components.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              http.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let segments = root.first as? [[Any]] else {
            return nil
        }

        let pieces = segments.compactMap { $0.first as? String }
        let combined = pieces.joined()
        return combined.isEmpty ? nil : combined
    }

    // MARK: - Candidate Matching Helpers

    private func hasChineseContent(_ lines: [LyricLine]) -> Bool {
        let transCount = lines.filter { ($0.translation?.isEmpty == false) }.count
        if transCount >= 3 { return true }
        let origChineseCount = lines.filter { LRCParser.containsChinese($0.original) }.count
        return origChineseCount >= max(3, lines.count / 3)
    }

    private func cleanTrackTitle(_ title: String) -> String {
        var cleaned = title
        let patterns = [
            #"\s*\(feat\.?[^)]*\)"#,
            #"\s*\[feat\.?[^\]]*\]"#,
            #"\s*-\s*Remastered.*"#,
            #"\s*\(Remastered[^)]*\)"#,
            #"\s*\(Radio Edit\)"#
        ]
        for p in patterns {
            if let regex = try? NSRegularExpression(pattern: p, options: .caseInsensitive) {
                cleaned = regex.stringByReplacingMatches(
                    in: cleaned,
                    range: NSRange(location: 0, length: (cleaned as NSString).length),
                    withTemplate: ""
                )
            }
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "'", with: "")
    }

    private func scoreCandidate(_ candidate: LyricSearchCandidate, against track: TrackInfo) -> Double {
        var score: Double = 0
        let targetTitle = normalize(cleanTrackTitle(track.title))
        let candTitle = normalize(cleanTrackTitle(candidate.title))

        if candTitle == targetTitle {
            score += 55
        } else if candTitle.contains(targetTitle) || targetTitle.contains(candTitle) {
            score += 35
        }

        let targetArtists = track.artist.components(separatedBy: ",").map { normalize($0) }
        let candArtist = normalize(candidate.artist)
        for artist in targetArtists where !artist.isEmpty {
            if candArtist.contains(artist) || artist.contains(candArtist) {
                score += 30
                break
            }
        }

        if candidate.durationMs > 0 && track.durationMs > 0 {
            let diffSec = abs(candidate.durationMs - track.durationMs) / 1000
            if diffSec <= 2 {
                score += 20
            } else if diffSec <= 5 {
                score += 12
            } else if diffSec <= 12 {
                score += 4
            } else {
                score -= 15
            }
        }

        return score
    }
}

private struct LRCLIBItemDTO: Decodable {
    let id: Int
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: Double?
    let syncedLyrics: String?
}
