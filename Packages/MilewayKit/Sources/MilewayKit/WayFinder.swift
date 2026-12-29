import Foundation

/// Finds which highways lead from one city to another, using the places where roads join.
public final class WayFinder: @unchecked Sendable {
    public struct Leg: Sendable, Hashable, Identifiable {
        public let road: Road, from: Double, to: Double
        public var miles: Double { abs(to - from) }
        public var isReversed: Bool { to < from }
        public var id: String { "\(road.id)|\(from)" }
        /// "Eastbound"
        public var direction: String { road.direction(reversed: isReversed) }
    }
    public struct Way: Sendable, Hashable, Identifiable {
        public let legs: [Leg]
        public var miles: Double { legs.reduce(0) { $0 + $1.miles } }
        public var id: String { legs.map(\.id).joined(separator: ">") }
        public var isOneRoad: Bool { legs.count == 1 }
    }
    private struct Join { let road: Int, mile: Double, other: Double }

    private let atlas: Atlas
    private let roads: [Road]
    private let joins: [[Join]]
    private let index: [String: Int]
    /// Where a road stops and starts again somewhere else. Nobody can drive across.
    private struct Break { let mile: Double, before: Coordinate, after: Coordinate }
    private let breaks: [Int: [Break]]

    public init(atlas: Atlas, folder: URL) throws {
        self.atlas = atlas
        let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("network.json"))) as? [[Any]] ?? []
        roads = rows.compactMap { atlas[$0[0] as? String ?? ""] }
        guard roads.count == rows.count else { throw AtlasError.badData }
        joins = rows.map { row in
            (row[1] as? [[Any]] ?? []).map { j in
                let v = j.map { ($0 as? NSNumber)?.doubleValue ?? 0 }
                return Join(road: Int(v[0]), mile: v[1], other: v[2])
            }
        }
        index = Dictionary(uniqueKeysWithValues: roads.enumerated().map { ($0.element.id, $0.offset) })
        var found: [Int: [Break]] = [:]
        for (i, r) in roads.enumerated() where r.lineCounts.count > 1 {
            let parts = atlas.line(r).parts
            for (a, b) in zip(parts, parts.dropFirst()) {
                guard let end = a.points.last, let start = b.points.first, let mile = a.miles.last, end.miles(to: start) > 3 else { continue }
                found[i, default: []].append(Break(mile: mile, before: end, after: start))
            }
        }
        breaks = found
    }

    /// Up to three different ways, the most direct first. Ways on fewer roads are favored over ones that keep changing.
    public func ways(from a: Coordinate, to b: Coordinate) -> [Way] {
        let straight = a.miles(to: b)
        guard straight > 3 else { return [] }
        var found: [Way] = []
        func add(_ w: Way?) {
            guard let w, !w.legs.isEmpty, w.miles < straight * 2.1 + 40 else { return }
            func main(_ w: Way) -> Set<String> { Set(w.legs.filter { $0.miles > w.miles * 0.12 }.map(\.road.id)) }
            guard !found.contains(where: { main($0) == main(w) }) else { return }
            found.append(w)
        }
        let best = search(a, b, without: [], slow: 1.28)
        add(best)
        if let longest = best?.legs.max(by: { $0.miles < $1.miles }) { add(search(a, b, without: [longest.road.id], slow: 1.28)) }
        add(search(a, b, without: Set(roads.filter { $0.kind.isInterstate || $0.kind == .toll }.map(\.id)), slow: 1))
        return found
    }

    private struct Node: Hashable { let road: Int; let mile: Double }

    private func search(_ a: Coordinate, _ b: Coordinate, without: Set<String>, slow: Double) -> Way? {
        let kinds: Set<RoadKind> = [.main, .city, .us, .toll, .state]
        func doors(_ c: Coordinate) -> [(Int, Double, Double)] {
            var near = atlas.roads(near: c, within: 9, kinds: kinds)
            if near.isEmpty { near = atlas.roads(near: c, within: 35, kinds: kinds) }
            return near.compactMap { n in without.contains(n.road.id) ? nil : index[n.road.id].map { ($0, n.mile, n.away) } }
        }
        let starts = doors(a), goals = doors(b)
        guard !starts.isEmpty, !goals.isEmpty else { return nil }
        // Every spot on a road where something can happen: a join, the start or the goal.
        var spots: [Int: [Double]] = [:]
        var goalAway: [Node: Double] = [:]
        for g in goals { goalAway[Node(road: g.0, mile: g.1)] = g.2 }
        func stops(_ r: Int) -> [Double] {
            if let s = spots[r] { return s }
            let s = Set(joins[r].map(\.mile) + starts.filter { $0.0 == r }.map(\.1) + goals.filter { $0.0 == r }.map(\.1)).sorted()
            spots[r] = s
            return s
        }
        func weight(_ r: Int) -> Double { roads[r].kind.isInterstate || roads[r].kind == .toll ? 1 : roads[r].kind == .us ? slow : slow * 1.06 }
        var cost: [Node: Double] = [:], from: [Node: Node] = [:], done = Set<Node>(), heap = Heap()
        for s in starts {
            let n = Node(road: s.0, mile: s.1)
            cost[n] = s.2 * 1.5
            heap.push(s.2 * 1.5, n)
        }
        var end: (Double, Node)?
        while let (c, n) = heap.pop() {
            if let end, c >= end.0 { break }
            guard done.insert(n).inserted else { continue }
            if let away = goalAway[n], c + away * 1.5 < end?.0 ?? .infinity { end = (c + away * 1.5, n) }
            func reach(_ m: Node, _ v: Double) {
                if v < cost[m] ?? .infinity { cost[m] = v; from[m] = n; heap.push(v, m) }
            }
            let s = stops(n.road), i = s.firstIndex(of: n.mile) ?? 0
            let holes = breaks[n.road] ?? []
            func isWhole(_ x: Double, _ y: Double) -> Bool { !holes.contains { $0.mile > min(x, y) + 0.15 && $0.mile < max(x, y) - 0.15 } }
            // Right at a break the same mile stands for two places. Which one it is depends on how we got there.
            var canGoBack = true, canGoOn = true, spot: Coordinate?
            if let hole = holes.first(where: { abs($0.mile - n.mile) <= 0.15 }) {
                let isBefore: Bool
                if let p = from[n], p.road == n.road { isBefore = p.mile < n.mile } else {
                    let c = from[n].map { atlas.line(roads[$0.road]).point(at: $0.mile) } ?? a
                    isBefore = c.miles(to: hole.before) < c.miles(to: hole.after)
                }
                (canGoBack, canGoOn, spot) = (isBefore, !isBefore, isBefore ? hole.before : hole.after)
            }
            if i > 0, canGoBack, isWhole(n.mile, s[i - 1]) { reach(Node(road: n.road, mile: s[i - 1]), c + (n.mile - s[i - 1]) * weight(n.road)) }
            if i + 1 < s.count, canGoOn, isWhole(n.mile, s[i + 1]) { reach(Node(road: n.road, mile: s[i + 1]), c + (s[i + 1] - n.mile) * weight(n.road)) }
            for j in joins[n.road] where j.mile == n.mile && !without.contains(roads[j.road].id) {
                // Leave the new road at the stop closest to where the two meet.
                guard let m = stops(j.road).min(by: { abs($0 - j.other) < abs($1 - j.other) }), abs(m - j.other) < 3 else { continue }
                if let spot, atlas.line(roads[j.road]).point(at: j.other).miles(to: spot) > 5 { continue }
                reach(Node(road: j.road, mile: m), c + 9)
            }
        }
        guard let end else { return nil }
        var path = [end.1]
        while let p = from[path.last!] { path.append(p) }
        path.reverse()
        var legs: [Leg] = [], i = 0
        while i < path.count {
            var k = i
            while k + 1 < path.count, path[k + 1].road == path[i].road { k += 1 }
            let leg = Leg(road: roads[path[i].road], from: path[i].mile, to: path[k].mile)
            if leg.miles > 0.6 { legs.append(leg) }
            i = k + 1
        }
        return Way(legs: legs)
    }

    private struct Heap {
        private var items: [(Double, Node)] = []
        mutating func push(_ c: Double, _ n: Node) {
            items.append((c, n))
            var i = items.count - 1
            while i > 0, items[i].0 < items[(i - 1) / 2].0 { items.swapAt(i, (i - 1) / 2); i = (i - 1) / 2 }
        }
        mutating func pop() -> (Double, Node)? {
            guard let top = items.first else { return nil }
            let last = items.removeLast()
            guard !items.isEmpty else { return top }
            items[0] = last
            var i = 0
            while true {
                var s = i
                for c in [2 * i + 1, 2 * i + 2] where c < items.count && items[c].0 < items[s].0 { s = c }
                if s == i { return top }
                items.swapAt(i, s)
                i = s
            }
        }
    }
}
