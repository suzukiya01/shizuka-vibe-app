import Foundation
import UIKit
import Vision

struct RouteInfo {
    var depStation = ""
    var depTime = ""
    var arrStation = ""
    var arrTime = ""
}

// 乗換案内のスクショから、出発駅・降りる駅・時刻を読み取る
enum RouteReader {
    static func read(_ image: UIImage, completion: @escaping (RouteInfo, [String]) -> Void) {
        guard let cg = image.cgImage else {
            completion(RouteInfo(), ["画像を読み込めませんでした"])
            return
        }
        let request = VNRecognizeTextRequest { req, _ in
            let obs = (req.results as? [VNRecognizedTextObservation]) ?? []
            var items: [(String, CGRect)] = []
            for o in obs {
                if let t = o.topCandidates(1).first?.string {
                    items.append((t, o.boundingBox))
                }
            }
            let rows = groupRows(items)
            let info = parse(rows)
            DispatchQueue.main.async {
                completion(info, rows)
            }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ja-JP", "en-US"]
        request.usesLanguageCorrection = true
        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
            do {
                try handler.perform([request])
            } catch {
                DispatchQueue.main.async {
                    completion(RouteInfo(), ["読み取り失敗: \(error.localizedDescription)"])
                }
            }
        }
    }

    // 同じ高さにある文字を1行にまとめる
    static func groupRows(_ items: [(String, CGRect)]) -> [String] {
        let sorted = items.sorted { $0.1.midY > $1.1.midY }
        var rows: [[(String, CGRect)]] = []
        for it in sorted {
            if let ref = rows.last?.first,
               abs(ref.1.midY - it.1.midY) < max(ref.1.height, it.1.height) * 0.6 {
                rows[rows.count - 1].append(it)
            } else {
                rows.append([it])
            }
        }
        return rows.map { row in
            row.sorted { $0.1.minX < $1.1.minX }.map { $0.0 }.joined(separator: " ")
        }
    }

    static func parse(_ rows: [String]) -> RouteInfo {
        var info = RouteInfo()
        guard let timeRe = try? NSRegularExpression(pattern: "([0-2]?[0-9])[:：]([0-5][0-9])") else {
            return info
        }
        for row in rows {
            let ns = row as NSString
            let matches = timeRe.matches(in: row, range: NSRange(location: 0, length: ns.length))
            for m in matches {
                let hour = Int(ns.substring(with: m.range(at: 1))) ?? 0
                let time = String(format: "%02d:%@", hour, ns.substring(with: m.range(at: 2)))
                var rest = ns.substring(from: m.range.location + m.range.length)
                    .trimmingCharacters(in: .whitespaces)
                guard let mark = rest.first, mark == "着" || mark == "発" else { continue }
                rest.removeFirst()
                let station = clean(rest)
                if station.isEmpty { continue }
                if mark == "発" {
                    if info.depStation.isEmpty {
                        info.depStation = station
                        info.depTime = time
                    }
                } else {
                    info.arrStation = station
                    info.arrTime = time
                }
            }
        }
        // 「20:54 ⇒ 21:24」のような見出しから到着時刻を補う
        if info.arrTime.isEmpty {
            for row in rows where row.contains("⇒") || row.contains("→") {
                let ns = row as NSString
                let matches = timeRe.matches(in: row, range: NSRange(location: 0, length: ns.length))
                if matches.count >= 2, let last = matches.last {
                    let hour = Int(ns.substring(with: last.range(at: 1))) ?? 0
                    info.arrTime = String(format: "%02d:%@", hour, ns.substring(with: last.range(at: 2)))
                    break
                }
            }
        }
        return info
    }

    static func clean(_ s: String) -> String {
        let drop: Set<Character> = [">", "〉", "›", "＞", "|", "｜"]
        let filtered = String(s.filter { !drop.contains($0) })
        let first = filtered.split(separator: " ").first.map(String.init) ?? ""
        return first.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
