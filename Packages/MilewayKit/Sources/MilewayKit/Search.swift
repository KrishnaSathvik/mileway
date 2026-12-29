import Foundation

/// Finds roads, cities and states the way people type them: 70, I70, Interstate 70, Route 66, Denver.
public struct Search: Sendable {
    public enum Hit: Sendable, Hashable, Identifiable {
        case road(Road), town(Atlas.TownEntry), state(String), between(Atlas.TownEntry, Atlas.TownEntry), crossing(String, String)
        public var id: String {
            switch self {
            case .road(let r): "r:" + r.id
            case .town(let t): "t:" + t.id
            case .state(let s): "s:" + s
            case .between(let a, let b): "b:\(a.id)-\(b.id)"
            case .crossing(let a, let b): "c:\(a)-\(b)"
            }
        }
    }

    public static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .replacingOccurrences(of: "ʻ", with: "").replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "").replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "saint ", with: "st ")
    }

    /// Names people use that are not on the map under that name.
    static let nicknames: [(String, [String])] = [
        ("pacific coast highway", ["pch"]), ("pch", ["pch"]), ("highway 1", ["pch"]), ("route 66", ["route-66"]), ("mother road", ["route-66"]),
        ("lincoln highway", ["US-30"]), ("loneliest road", ["US-50"]), ("great river road", ["US-61"]), ("overseas highway", ["US-1"]), ("national road", ["US-40"]),
        ("mass pike", ["mass-pike"]), ("the pike", ["mass-pike"]), ("jersey turnpike", ["nj-turnpike"]), ("thruway", ["ny-thruway"]), ("lbj", ["I-635-TX"]), ("lbj freeway", ["I-635-TX"]),
        ("capital beltway", ["I-495-DC", "I-495-MD", "I-495-VA"]), ("beltway", ["I-495-DC", "I-495-MD", "I-495-VA", "I-695-MD"]), ("blue star", ["blue-ridge"]),
        ("alligator alley", ["I-75"]), ("grapevine", ["I-5"]), ("million dollar highway", ["US-550"]), ("alaska highway", ["ak1"]), ("dan ryan", ["I-90", "I-94"]),
    ]

    let atlas: Atlas
    private let names: [(road: Road, name: String)]

    public init(_ atlas: Atlas) {
        self.atlas = atlas
        names = atlas.roads.map { ($0, Self.fold($0.title)) }
    }

    /// - Parameter here: when known, nearby roads with the same number come first.
    public func hits(_ text: String, near here: Coordinate? = nil, limit: Int = 40) -> [Hit] {
        let q = Self.fold(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        if let pair = between(q) { return [pair] + (roadHits(q, here).prefix(6)) }
        var result = roadHits(q, here)
        let state = States.codes.filter { let n = Self.fold(States.name($0)); return n == q || (q.count > 2 && n.hasPrefix(q)) || ($0.lowercased() == q) }.prefix(4).map(Hit.state)
        let town = townHits(q)
        // A full match on a state or a big city beats roads whose name only contains the word.
        if q.contains(where: \.isNumber) { result += state + town } else { result = Array(state) + Array(town.prefix(3)) + result + Array(town.dropFirst(3)) }
        var seen = Set<String>()
        return Array(result.filter { seen.insert($0.id).inserted }.prefix(limit))
    }

    // MARK: Numbers

    struct Number { var digits: String; var suffix: String; var family: String? }

    static func number(in q: String) -> Number? {
        var t = q.replacingOccurrences(of: "-", with: " ")
        var family: String?
        for (word, f) in [("interstate highway", "i"), ("interstate", "i"), ("us highway", "us"), ("us route", "us"), ("u s", "us"), ("us", "us"), ("state route", "state"), ("state highway", "state"), ("state road", "state"), ("highway", "any"), ("hwy", "any"), ("route", "any"), ("rte", "any"), ("rt", "any"), ("sr", "state"), ("loop", "state"), ("the", "any"), ("i", "i")] where t.hasPrefix(word) {
            let rest = t.dropFirst(word.count)
            guard let first = rest.first, first == " " || first.isNumber else { continue }
            family = f == "any" ? nil : f
            t = rest.trimmingCharacters(in: .whitespaces)
            break
        }
        // A state in front: "CO 470", "colorado 470", "C-470", "E-470".
        if family == nil, let space = t.lastIndex(of: " "), let code = States.code(for: String(t[..<space])), t[t.index(after: space)...].first?.isNumber == true {
            family = code
            t = String(t[t.index(after: space)...])
        } else if family == nil, let first = t.first, "ce".contains(first), t.dropFirst().drop(while: { $0 == " " }).first?.isNumber == true {
            family = first == "c" ? "CO" : "e"
            t = String(t.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        let digits = t.prefix(while: \.isNumber)
        guard !digits.isEmpty else { return nil }
        let suffix = t.dropFirst(digits.count).trimmingCharacters(in: .whitespaces)
        guard suffix.isEmpty || ["e", "w", "n", "s", "c"].contains(suffix) else { return nil }
        return Number(digits: String(digits), suffix: suffix.uppercased(), family: family)
    }

    private func roadHits(_ q: String, _ here: Coordinate?) -> [Hit] {
        if let n = Self.number(in: q) {
            func score(_ r: Road) -> Double? {
                let own = r.number.uppercased(), digits = own.filter(\.isNumber)
                let named = r.kind == .toll || r.kind == .scenic || r.kind == .historic
                let exact = digits == n.digits && !digits.isEmpty && (n.suffix.isEmpty || own.hasSuffix(n.suffix))
                guard exact || (digits.hasPrefix(n.digits) && n.suffix.isEmpty && digits.count <= 3 && n.digits.count < 3 && !named) else { return nil }
                if let f = n.family {
                    switch f {
                    case "i": guard r.kind.isInterstate else { return nil }
                    case "us": guard r.kind == .us else { return nil }
                    case "state": guard r.kind == .state else { return nil }
                    case "e": guard r.id == "e470" else { return nil }
                    default: guard r.states.contains(f), !(f == "CO" && q.hasPrefix("c") && r.kind.isInterstate) else { return nil }
                    }
                }
                var s = exact ? 0.0 : 100
                if let f = n.family, f.count == 2, f != "us", r.kind == .state { s -= 3 }
                s += [.main: 0, .historic: 1, .us: 3, .city: 2, .toll: 4, .state: 5, .scenic: 4][r.kind] ?? 6
                if let here, r.miles < 200 { s += min(here.miles(to: r.middle) / 400, 6) - 3 }
                return s - min(r.miles, 3000) / 4000
            }
            return atlas.roads.compactMap { r in score(r).map { ($0, r) } }.sorted { $0.0 < $1.0 }.map { .road($0.1) }
        }
        var ids = Self.nicknames.filter { $0.0 == q || (q.count > 3 && $0.0.hasPrefix(q)) }.flatMap(\.1).compactMap { atlas[$0] }
        if q.count > 2 { ids += names.filter { $0.name.hasPrefix(q) }.map(\.road) + names.filter { $0.name.contains(" " + q) }.map(\.road) }
        return ids.map(Hit.road)
    }

    // MARK: Towns

    public func towns(_ text: String, limit: Int = 12) -> [Atlas.TownEntry] {
        var q = Self.fold(text).trimmingCharacters(in: .whitespacesAndNewlines), state: String?
        if let comma = q.firstIndex(of: ",") {
            let rest = q[q.index(after: comma)...].trimmingCharacters(in: .whitespaces)
            state = States.code(for: rest)
            q = String(q[..<comma])
        } else if let space = q.lastIndex(of: " "), let code = States.code(for: String(q[q.index(after: space)...])), q.count > 5 {
            // "Portland ME"
            let front = String(q[..<space])
            if atlas.towns.contains(where: { $0.folded == front && $0.state == code }) { (q, state) = (front, code) }
        }
        guard q.count > 1 else { return [] }
        var full: [Atlas.TownEntry] = [], begins: [Atlas.TownEntry] = []
        // The list is sorted by size, so the biggest come first.
        for t in atlas.towns where state == nil || t.state == state {
            if t.folded == q { full.append(t) } else if begins.count < limit, t.folded.hasPrefix(q) { begins.append(t) }
        }
        // A big city that only begins with the word beats a tiny town with exactly that name.
        let merged = (full + begins).sorted { a, b in
            let x = Double(a.people) * (a.folded == q ? 6 : 1), y = Double(b.people) * (b.folded == q ? 6 : 1)
            return x > y
        }
        return Array(merged.prefix(limit))
    }

    private func townHits(_ q: String) -> [Hit] { towns(q, limit: 10).map(Hit.town) }

    /// "Chicago to St. Louis", "Denver and Kansas City", or two states.
    private func between(_ q: String) -> Hit? {
        for word in [" to ", " and ", " - "] {
            guard let r = q.range(of: word) else { continue }
            var a = String(q[..<r.lowerBound])
            for lead in ["roads between ", "highways between ", "between ", "from ", "roads crossing ", "highways crossing "] where a.hasPrefix(lead) { a = String(a.dropFirst(lead.count)) }
            let b = String(q[r.upperBound...])
            if let x = States.code(for: a), let y = States.code(for: b), a.count > 2, b.count > 2, a != "new york", b != "new york" { return .crossing(x, y) }
            if let x = towns(a, limit: 1).first, let y = towns(b, limit: 1).first, x != y { return .between(x, y) }
        }
        return nil
    }
}
