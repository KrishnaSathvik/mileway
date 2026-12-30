import Foundation

/// Everything along one road, by mile from its west or south end.
public struct RoadDetail: Sendable {
    public struct StatePart: Hashable, Sendable, Identifiable {
        public let code: String, from: Double, to: Double
        public var id: Double { from }
        public var miles: Double { to - from }
        public var name: String { States.name(code) }
    }
    public struct Town: Hashable, Sendable, Identifiable {
        public let name: String, state: String, mile: Double, people: Int, at: Coordinate
        /// 1 for the biggest cities on the road, 3 for small towns.
        public let rank: Int
        public var id: String { "\(name)|\(state)|\(mile)" }
        public var place: Place { Place(name: name, state: state) }
    }
    public struct Exit: Hashable, Sendable, Identifiable {
        public let number: String, mile: Double
        /// The names on the exit sign, and the roads it leads to.
        public let toward: [String], roads: [String]
        public var id: String { "\(number)|\(mile)" }
    }
    public struct Meeting: Hashable, Sendable, Identifiable {
        public let road: String, mile: Double
        public var id: String { "\(road)|\(mile)" }
    }
    public struct Shared: Hashable, Sendable, Identifiable {
        public let road: String, from: Double, to: Double
        public var id: String { "\(road)|\(from)" }
        public var miles: Double { to - from }
    }
    public enum SightKind: String, Sendable, CaseIterable { case np, nat, sp, tunnel, bridge, pass, river }
    public struct Sight: Hashable, Sendable, Identifiable {
        public let kind: SightKind, name: String, mile: Double
        /// Miles away from the road. 0 means on the road.
        public let away: Double
        public let size: Double
        /// States it lies in, where that is not simply the state the road is in at that mile.
        public let states: [String]
        public var id: String { "\(name)|\(mile)" }
        public var isOnTheRoad: Bool { away < 0.6 || kind == .tunnel || kind == .bridge || kind == .pass || kind == .river }
    }

    public let states: [StatePart]
    public let towns: [Town]
    public let exits: [Exit]
    public let meetings: [Meeting]
    public let shared: [Shared]
    public let sights: [Sight]
    /// Height in feet, evenly spaced from the first mile to the last.
    public let heights: [Double]
    public let tolls: [ClosedRange<Double>]
    /// Other names the road carries for part of its way, with how many miles.
    public let names: [(name: String, miles: Double)]
    /// Three-digit roads that branch from this one.
    public let branches: [String]
    /// Where each unbroken piece starts and ends.
    let partMiles: [Double]

    init(data: Data) throws {
        guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AtlasError.badData }
        func rows(_ key: String) -> [[Any]] { o[key] as? [[Any]] ?? [] }
        func d(_ v: Any) -> Double { (v as? NSNumber)?.doubleValue ?? 0 }
        func s(_ v: Any) -> String { v as? String ?? "" }
        states = rows("states").map { StatePart(code: s($0[0]), from: d($0[1]), to: d($0[2])) }
        towns = rows("towns").map { Town(name: s($0[0]), state: s($0[1]), mile: d($0[2]), people: Int(d($0[3])), at: Coordinate(lon: d($0[4]), lat: d($0[5])), rank: Int(d($0[6]))) }
        exits = rows("exits").map { Exit(number: s($0[0]), mile: d($0[1]), toward: $0[2] as? [String] ?? [], roads: $0[3] as? [String] ?? []) }
        meetings = rows("meets").map { Meeting(road: s($0[0]), mile: d($0[1])) }
        shared = rows("shares").map { Shared(road: s($0[0]), from: d($0[1]), to: d($0[2])) }
        sights = rows("sights").compactMap { r in SightKind(rawValue: s(r[0])).map { Sight(kind: $0, name: s(r[1]), mile: d(r[2]), away: d(r[3]), size: d(r[4]), states: r.count > 5 ? r[5] as? [String] ?? [] : []) } }.sorted { $0.mile < $1.mile }
        heights = (o["prof"] as? [Any] ?? []).map(d)
        tolls = rows("toll").map { d($0[0])...max(d($0[0]), d($0[1])) }
        names = rows("names").map { (s($0[0]), d($0[1])) }
        branches = o["kids"] as? [String] ?? []
        partMiles = (o["parts"] as? [Any] ?? []).map(d)
    }

    public func state(at mile: Double) -> StatePart? { states.first { mile >= $0.from && mile <= $0.to } ?? (mile < 1 ? states.first : states.last) }

    /// The closest place to a mile, or nothing when even that is far away. The ends of the road count as places too.
    public func near(_ mile: Double, _ road: Road, prefersCities: Bool = false) -> (name: String, mile: Double)? {
        var all: [(name: String, mile: Double, off: Double)] = towns.map { ($0.place.short, $0.mile, abs($0.mile - mile) + (prefersCities ? Double($0.rank) * 2 : 0)) }
        if !road.isLoop {
            if let a = road.start { all.append((a.short, 0, mile + (prefersCities ? 6 : 0))) }
            if let b = road.end { all.append((b.short, road.miles, abs(road.miles - mile) + (prefersCities ? 6 : 0))) }
        }
        guard let best = all.min(by: { $0.off < $1.off }), abs(best.mile - mile) <= 30 else { return nil }
        return (best.name, best.mile)
    }

    /// The states a sight is in. Two for a bridge across a state line, or a park on both sides of one.
    public func states(of sight: Sight) -> [String] { sight.states.isEmpty ? [state(at: sight.mile)?.code].compactMap { $0 } : sight.states }

    /// True where the road stops and starts again somewhere else.
    public func isBroken(at mile: Double) -> Bool { partMiles.dropFirst().dropLast().contains { abs($0 - mile) < 0.3 } }

    public func height(at mile: Double, of total: Double) -> Double {
        guard heights.count > 1, total > 0 else { return heights.first ?? 0 }
        let x = min(max(mile / total, 0), 1) * Double(heights.count - 1), i = min(Int(x), heights.count - 2)
        return heights[i] + (heights[i + 1] - heights[i]) * (x - Double(i))
    }

    /// Feet climbed and feet lost from one end to the other, leaving out small bumps.
    public var climb: (up: Double, down: Double) {
        var up = 0.0, down = 0.0
        guard var last = heights.first else { return (0, 0) }
        for h in heights where abs(h - last) >= 60 {
            if h > last { up += h - last } else { down += last - h }
            last = h
        }
        return (up, down)
    }
}

public enum AtlasError: Error { case missing, badData }
