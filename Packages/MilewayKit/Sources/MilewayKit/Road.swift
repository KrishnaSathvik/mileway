import Foundation

public struct Coordinate: Hashable, Sendable, Codable {
    public var lon: Double, lat: Double
    public init(lon: Double, lat: Double) { self.lon = lon; self.lat = lat }

    /// Miles in a straight line.
    public func miles(to other: Coordinate) -> Double {
        let r = Double.pi / 180
        let dLat = (other.lat - lat) * r, dLon = (other.lon - lon) * r
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat * r) * cos(other.lat * r) * sin(dLon / 2) * sin(dLon / 2)
        return 3958.76 * 2 * asin(min(1, a.squareRoot()))
    }

    /// Compass direction to another point, 0 is north and 90 is east.
    public func heading(to other: Coordinate) -> Double {
        let r = Double.pi / 180
        let y = sin((other.lon - lon) * r) * cos(other.lat * r)
        let x = cos(lat * r) * sin(other.lat * r) - sin(lat * r) * cos(other.lat * r) * cos((other.lon - lon) * r)
        let h = atan2(y, x) / r
        return h < 0 ? h + 360 : h
    }
}

/// A town with its state, such as Cove Fort, UT.
public struct Place: Hashable, Sendable, Codable {
    public var name: String, state: String
    public init(name: String, state: String) { self.name = name; self.state = state }
    /// "Cove Fort, Utah"
    public var full: String { state == "DC" ? "Washington, D.C." : "\(name), \(States.name(state))" }
    public var short: String { state == "DC" ? "Washington, D.C." : "\(name), \(state)" }
}

public enum RoadKind: String, Codable, Sendable, CaseIterable {
    case main, city, us, state, toll, scenic, historic
    public var isInterstate: Bool { self == .main || self == .city }

    /// What a person would call it.
    public var label: String {
        switch self {
        case .main: "Interstate"
        case .city: "City Interstate"
        case .us: "US highway"
        case .state: "State highway"
        case .toll: "Toll road"
        case .scenic: "Scenic road"
        case .historic: "Historic road"
        }
    }
    public var plural: String {
        switch self {
        case .main: "Interstates"
        case .city: "City Interstates"
        case .us: "US highways"
        case .state: "State highways"
        case .toll: "Toll roads"
        case .scenic: "Scenic roads"
        case .historic: "Historic roads"
        }
    }
    /// The same words in the middle of a sentence. Only Interstate and US keep their capitals.
    public var labelInside: String { Self.inside(label) }
    public var pluralInside: String { Self.inside(plural) }
    private static func inside(_ words: String) -> String { words.hasPrefix("Interstate") || words.hasPrefix("US") ? words : words.prefix(1).lowercased() + words.dropFirst() }
}

/// The sign a road wears. `family` is "i" for Interstates, "us" for US highways, "hist" for old Route 66,
/// "name" for roads known by a name, or the two letters of a state.
public struct RoadSign: Hashable, Sendable, Codable {
    public var family: String, text: String
    public init(family: String, text: String) { self.family = family; self.text = text }
    public var id: String { family + "/" + text }
}

public struct Road: Identifiable, Hashable, Sendable {
    public let id: String
    public let kind: RoadKind
    /// The number alone, such as "70" or "35E".
    public let number: String
    /// "Interstate 70"
    public let title: String
    /// "I-70"
    public let short: String
    public let sign: RoadSign
    /// The west or south end, then the east or north end.
    public let start: Place?, end: Place?
    public let miles: Double
    /// The length comes from the official log. Otherwise it was measured on the map.
    public let isOfficialLength: Bool
    public let states: [String]
    public let isLoop: Bool, isEastWest: Bool
    /// The height of the highest point stands on a sign or in the road's own records. Others are worked out and shown in tens.
    let isHeightSigned: Bool
    public var topFeet: Double { isHeightSigned ? highestFeet : Describe.round10(highestFeet) }
    public let highestFeet: Double, highestMile: Double, lowestFeet: Double, lowestMile: Double
    public let bigCities: Int, exits: Int, meets: Int
    /// The year it got its number, or when its first part opened.
    public let year: Int?, isOpeningYear: Bool
    public let tollMiles: Double
    /// Where else people pay: "bridge" for a bridge or tunnel, "lanes" for fast lanes only, "part" for a part that isn't measured.
    public let pay: String?
    /// The page its length, ends and tolls were compared with.
    public let source: URL?
    /// How many times the road stops and starts again further on.
    public let gaps: Int
    /// West, south, east, north.
    public let box: [Double]
    /// For city roads: the place they belong to.
    public let place: Place?
    /// For three-digit Interstates: the road they branch from.
    public let parent: String?
    /// A light outline for small drawings.
    public let outline: [[Coordinate]]

    let lineAt: Int, lineLength: Int, lineCounts: [Int]
    let detailAt: Int, detailLength: Int

    public static func == (a: Road, b: Road) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }

    /// The digits of the number, or nil for roads with a name only.
    public var digits: Int? { Int(number.filter(\.isNumber)) }
    public var middle: Coordinate { Coordinate(lon: (box[0] + box[2]) / 2, lat: (box[1] + box[3]) / 2) }

    /// "Cove Fort, Utah to Baltimore, Maryland", or where the ring is.
    public var route: String {
        if isLoop { return place.map { "A full circle around \($0.name)" } ?? "A full circle" }
        guard let start, let end else { return stateNames }
        if start == end { return "In and around \(start.full)" }
        if start.state == end.state { return "\(start.name) to \(end.name), \(States.name(end.state))" }
        return "\(start.full) to \(end.full)"
    }
    public var stateNames: String { States.list(states) }

    /// Shorter roads are told apart by their city, longer ones by their ends.
    public var whereabouts: String {
        if let place, miles < 90 || isLoop { return place.full }
        if let start, let end { return start.state == end.state ? "\(start.name) to \(end.name), \(States.name(end.state))" : "\(start.short) to \(end.short)" }
        return stateNames
    }

    public func direction(reversed: Bool) -> String {
        if isLoop { return reversed ? "Counterclockwise" : "Clockwise" }
        return isEastWest ? (reversed ? "Westbound" : "Eastbound") : (reversed ? "Southbound" : "Northbound")
    }
    /// "West to east"
    public var way: String { isLoop ? "All the way around" : isEastWest ? "West to east" : "South to north" }
}

extension Road: Decodable {
    enum Key: String, CodingKey { case id, kind, n, title, short, sign, a, b, mi, src, states, dir, hi, lo, big, exits, meets, year, toll, gaps, box, line, thumb, place, parent, at, signed, opened, pay, url }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        func place(_ key: Key) throws -> Place? {
            guard let p = try c.decodeIfPresent([String].self, forKey: key), p.count == 2 else { return nil }
            return Place(name: p[0], state: p[1])
        }
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(RoadKind.self, forKey: .kind)
        number = try c.decode(String.self, forKey: .n)
        title = try c.decode(String.self, forKey: .title)
        short = try c.decode(String.self, forKey: .short)
        let s = try c.decode([String].self, forKey: .sign)
        sign = RoadSign(family: s[0], text: s[1])
        start = try place(.a)
        end = try place(.b)
        miles = try c.decode(Double.self, forKey: .mi)
        isOfficialLength = try c.decode(String.self, forKey: .src) == "official"
        states = try c.decode([String].self, forKey: .states)
        let dir = try c.decode(String.self, forKey: .dir)
        isLoop = dir == "loop"
        isEastWest = dir == "ew"
        let hi = try c.decode([Double].self, forKey: .hi), lo = try c.decode([Double].self, forKey: .lo)
        (highestFeet, highestMile, lowestFeet, lowestMile) = (hi[0], hi[1], lo[0], lo[1])
        isHeightSigned = try c.decodeIfPresent(Int.self, forKey: .signed) != nil
        bigCities = try c.decode(Int.self, forKey: .big)
        exits = try c.decode(Int.self, forKey: .exits)
        meets = try c.decode(Int.self, forKey: .meets)
        year = try c.decodeIfPresent(Int.self, forKey: .year)
        isOpeningYear = try c.decodeIfPresent(Int.self, forKey: .opened) != nil
        pay = try c.decodeIfPresent(String.self, forKey: .pay)
        source = try c.decodeIfPresent(String.self, forKey: .url).flatMap { URL(string: "https://en.wikipedia.org/wiki/" + $0) }
        tollMiles = try c.decode(Double.self, forKey: .toll)
        gaps = try c.decode(Int.self, forKey: .gaps)
        box = try c.decode([Double].self, forKey: .box)
        self.place = try place(.place)
        parent = try c.decodeIfPresent(String.self, forKey: .parent)
        var line = try c.nestedUnkeyedContainer(forKey: .line)
        lineAt = try line.decode(Int.self)
        lineLength = try line.decode(Int.self)
        lineCounts = try line.decode([Int].self)
        var outline: [[Coordinate]] = []
        var thumb = try c.nestedUnkeyedContainer(forKey: .thumb)
        while !thumb.isAtEnd {
            var one = try thumb.nestedUnkeyedContainer()
            let text = try one.decode(String.self), count = try one.decode(Int.self)
            let data = Data(base64Encoded: text) ?? Data()
            var at = 0
            outline.append(Packed.points([UInt8](data), at: &at, count: count, scale: 1e4))
        }
        self.outline = outline
        let at = try c.decode([Int].self, forKey: .at)
        (detailAt, detailLength) = (at[0], at[1])
    }
}

/// Points stored as small steps from one to the next.
enum Packed {
    static func points(_ bytes: [UInt8], at: inout Int, count: Int, scale: Double) -> [Coordinate] {
        var result: [Coordinate] = []
        result.reserveCapacity(count)
        var x = 0, y = 0
        func next(_ at: inout Int) -> Int {
            var shift = 0, value = 0
            while at < bytes.count {
                let b = Int(bytes[at])
                at += 1
                value |= (b & 127) << shift
                if b < 128 { break }
                shift += 7
            }
            return (value >> 1) ^ -(value & 1)
        }
        for _ in 0..<count {
            x += next(&at)
            y += next(&at)
            result.append(Coordinate(lon: Double(x) / scale, lat: Double(y) / scale))
        }
        return result
    }
}
