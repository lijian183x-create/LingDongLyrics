import Foundation

enum LRCParser {
    struct TimedText {
        let time: TimeInterval
        let text: String
    }

    static func parse(_ rawLRC: String) -> [TimedText] {
        var results: [TimedText] = []
        var globalOffsetSeconds: TimeInterval = 0

        let lines = rawLRC.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        let tagPattern = #"\[(\d{1,3}):(\d{1,2})(?:[\.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: tagPattern) else { return [] }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }

            // Handle [offset:ms]
            if trimmed.lowercased().hasPrefix("[offset:"), trimmed.hasSuffix("]") {
                let inner = trimmed.dropFirst(8).dropLast()
                if let ms = Double(inner.trimmingCharacters(in: .whitespaces)) {
                    globalOffsetSeconds = ms / 1000.0
                }
                continue
            }

            let nsLine = trimmed as NSString
            let matches = regex.matches(in: trimmed, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }

            let lastRange = matches.last!.range
            let contentStart = lastRange.location + lastRange.length
            var lyricText = nsLine.substring(from: contentStart)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            lyricText = decodeHTMLEntities(lyricText)

            guard !lyricText.isEmpty else { continue }

            for match in matches {
                let minStr = nsLine.substring(with: match.range(at: 1))
                let secStr = nsLine.substring(with: match.range(at: 2))
                var fracSeconds: Double = 0
                if match.range(at: 3).location != NSNotFound {
                    let fracStr = nsLine.substring(with: match.range(at: 3))
                    if let rawFrac = Double(fracStr) {
                        switch fracStr.count {
                        case 1: fracSeconds = rawFrac / 10.0
                        case 2: fracSeconds = rawFrac / 100.0
                        default: fracSeconds = rawFrac / 1000.0
                        }
                    }
                }
                let minutes = Double(minStr) ?? 0
                let seconds = Double(secStr) ?? 0
                let totalTime = max(0, minutes * 60.0 + seconds + fracSeconds + globalOffsetSeconds)
                results.append(TimedText(time: totalTime, text: lyricText))
            }
        }

        return results.sorted { $0.time < $1.time }
    }

    static func merge(
        originalLRC: String,
        translatedLRC: String?,
        romajiLRC: String? = nil,
        convertToSimplified: Bool = true
    ) -> [LyricLine] {
        let originals = parse(originalLRC)
        guard !originals.isEmpty else { return [] }

        let translations = translatedLRC.map { parse($0) } ?? []
        let romajis = romajiLRC.map { parse($0) } ?? []

        // Detect cases where a single LRC contains duplicate timestamps (line 1 = original, line 2 = Chinese)
        var deduped: [LyricLine] = []
        var idx = 0
        while idx < originals.count {
            let current = originals[idx]
            if translations.isEmpty,
               idx + 1 < originals.count,
               abs(originals[idx + 1].time - current.time) < 0.08 {
                let second = originals[idx + 1]
                let orig = maybeSimplify(current.text, enabled: convertToSimplified)
                let trans = maybeSimplify(second.text, enabled: convertToSimplified)
                deduped.append(LyricLine(time: current.time, original: orig, translation: trans))
                idx += 2
                continue
            }

            let matchedTrans = findClosest(time: current.time, in: translations, tolerance: 0.45)
            let matchedRomaji = findClosest(time: current.time, in: romajis, tolerance: 0.45)

            let finalOrig = containsChinese(current.text)
                ? maybeSimplify(current.text, enabled: convertToSimplified)
                : current.text

            let finalTrans: String?
            if let matchedTrans,
               !matchedTrans.isEmpty,
               matchedTrans != "//",
               matchedTrans.lowercased() != current.text.lowercased() {
                finalTrans = maybeSimplify(matchedTrans, enabled: convertToSimplified)
            } else {
                finalTrans = nil
            }

            deduped.append(
                LyricLine(
                    time: current.time,
                    original: finalOrig,
                    translation: finalTrans,
                    romaji: matchedRomaji
                )
            )
            idx += 1
        }

        return deduped
    }

    static func convertToSimplifiedChinese(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, "Hant-Hans" as CFString, false)
        return mutable as String
    }

    static func maybeSimplify(_ text: String, enabled: Bool) -> String {
        enabled ? convertToSimplifiedChinese(text) : text
    }

    static func containsChinese(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            if (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value) {
                return true
            }
        }
        return false
    }

    static func activeLineIndex(in lines: [LyricLine], at time: TimeInterval) -> Int {
        guard !lines.isEmpty else { return -1 }
        var low = 0
        var high = lines.count - 1
        var answer = -1
        while low <= high {
            let mid = (low + high) / 2
            if lines[mid].time <= time {
                answer = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return answer
    }

    static func decodeHTMLEntities(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }

    private static func findClosest(
        time: TimeInterval,
        in list: [TimedText],
        tolerance: TimeInterval
    ) -> String? {
        guard !list.isEmpty else { return nil }
        var best: TimedText?
        var bestDelta = tolerance
        for item in list {
            let delta = abs(item.time - time)
            if delta <= bestDelta {
                bestDelta = delta
                best = item
            }
        }
        return best?.text
    }
}
