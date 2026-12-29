import Foundation

/// All the roads that come with the app.
public final class Atlas: @unchecked Sendable {
    public let roads: [Road]
    public let byID: [String: Road]
    public let towns: [TownEntry]
    private let lineBytes: [UInt8]
    private let detailData: Data
    private let lock = NSLock()
    private var details: [String: RoadDetail] = [:]
    private var lines: [String: RoadLine] = [:]

    /// A town people can look for.
    public struct TownEntry: Sendable, Hashable, Identifiable {
        public let name: String, state: String, people: Int, at: Coordinate
        public var id: String { "\(name), \(state)" }
        public var place: Place { Place(name: name, state: state) }
        let folded: String
    }

    public init(folder: URL) throws {
        func data(_ name: String) throws -> Data { try Data(contentsOf: folder.appendingPathComponent(name), options: .mappedIfSafe) }
        roads = try JSONDecoder().decode([Road].self, from: data("roads.json"))
        byID = Dictionary(uniqueKeysWithValues: roads.map { ($0.id, $0) })
        lineBytes = [UInt8](try data("lines.bin"))
        detailData = try data("details.bin")
        let rows = try JSONSerialization.jsonObject(with: data("towns.json")) as? [[Any]] ?? []
        towns = rows.map { r in
            let name = r[0] as? String ?? ""
            func d(_ i: Int) -> Double { (r[i] as? NSNumber)?.doubleValue ?? 0 }
            return TownEntry(name: name, state: r[1] as? String ?? "", people: Int(d(2)), at: Coordinate(lon: d(3), lat: d(4)), folded: Search.fold(name))
        }
    }

    public subscript(id: String) -> Road? { byID[id] }

    public func detail(_ road: Road) -> RoadDetail? {
        lock.lock()
        if let known = details[road.id] { lock.unlock(); return known }
        lock.unlock()
        let from = detailData.startIndex + road.detailAt
        let packed = Data(detailData[from..<(from + road.detailLength)])
        guard let plain = try? (packed as NSData).decompressed(using: .zlib) as Data, let made = try? RoadDetail(data: plain) else { return nil }
        lock.lock()
        details[road.id] = made
        lock.unlock()
        return made
    }

    public func line(_ road: Road) -> RoadLine {
        lock.lock()
        if let known = lines[road.id] { lock.unlock(); return known }
        lock.unlock()
        var at = road.lineAt
        let points = road.lineCounts.map { Packed.points(lineBytes, at: &at, count: $0, scale: 1e5) }
        let made = RoadLine(points: points, bounds: detail(road)?.partMiles ?? [], total: road.miles)
        lock.lock()
        lines[road.id] = made
        lock.unlock()
        return made
    }

    /// Roads near a spot, closest first.
    public func roads(near c: Coordinate, within miles: Double, kinds: Set<RoadKind> = Set(RoadKind.allCases)) -> [(road: Road, mile: Double, away: Double)] {
        let dLat = miles / 69, dLon = miles / (69 * max(cos(c.lat * .pi / 180), 0.2))
        return roads.compactMap { road -> (road: Road, mile: Double, away: Double)? in
            guard kinds.contains(road.kind), c.lon > road.box[0] - dLon, c.lon < road.box[2] + dLon, c.lat > road.box[1] - dLat, c.lat < road.box[3] + dLat else { return nil }
            let n = line(road).nearest(to: c)
            return n.away <= miles ? (road, n.mile, n.away) : nil
        }.sorted { $0.away < $1.away }
    }

    /// The road that stands for a piece of the map, given as west, south, east and north: the biggest sort of road there,
    /// and of those the longest one near the middle, or else the one closest to it.
    public func mainRoad(in box: [Double], kinds: Set<RoadKind> = Set(RoadKind.allCases)) -> Road? {
        let middle = Coordinate(lon: (box[0] + box[2]) / 2, lat: (box[1] + box[3]) / 2)
        let near = Coordinate(lon: box[0], lat: middle.lat).miles(to: middle) / 2
        for kind in [RoadKind.main, .us, .city, .scenic, .historic, .toll, .state] where kinds.contains(kind) {
            let here = roads.filter { $0.kind == kind && $0.box[0] <= box[2] && $0.box[2] >= box[0] && $0.box[1] <= box[3] && $0.box[3] >= box[1] && line($0).passes(through: box) }
                .map { (road: $0, away: line($0).nearest(to: middle).away) }
            if let long = here.filter({ $0.away <= near }).max(by: { $0.road.miles < $1.road.miles }) { return long.road }
            if let close = here.min(by: { $0.away < $1.away }) { return close.road }
        }
        return nil
    }

    public func roads(in state: String) -> [Road] { roads.filter { $0.states.contains(state) } }

    /// How many miles of a road lie in a state.
    public func miles(of road: Road, in state: String) -> Double {
        road.states.count == 1 ? road.miles : (detail(road)?.states.filter { $0.code == state }.reduce(0) { $0 + $1.miles } ?? 0)
    }

    /// The town closest to a spot, bigger ones a little favored.
    public func town(near c: Coordinate, within miles: Double = 25) -> TownEntry? {
        var best: (score: Double, town: TownEntry)?
        for t in towns where abs(t.at.lat - c.lat) < miles / 69 && abs(t.at.lon - c.lon) < miles / 40 {
            let score = c.miles(to: t.at) / pow(Double(max(t.people, 50)), 0.18)
            if score < (best?.score ?? .infinity), c.miles(to: t.at) <= miles { best = (score, t) }
        }
        return best?.town
    }
}
