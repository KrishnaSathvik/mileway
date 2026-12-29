import Foundation

/// A metro area and what each of its highways is for.
public struct City: Codable, Sendable, Hashable, Identifiable {
    public struct Step: Codable, Sendable, Hashable, Identifiable {
        /// The road, and the stretch of it that lies in the area.
        public let road: String, from: Double, to: Double
        /// "Straight through, north and south"
        public let role: String
        /// Two or three plain sentences.
        public let text: String
        public var id: String { road }
    }
    public let id: String, name: String, state: String
    public let lon: Double, lat: Double
    /// West, south, east, north of the area to show.
    public let box: [Double]
    public let intro: String
    public let steps: [Step]
    public var place: Place { Place(name: name, state: state) }
}

/// Roads that belong together.
public struct RoadCollection: Codable, Sendable, Hashable, Identifiable {
    public struct Entry: Codable, Sendable, Hashable { public let road: String; public let note: String }
    public let id: String, title: String, text: String
    public let roads: [Entry]
}

/// One moment in the building of the highways.
public struct Moment: Codable, Sendable, Hashable, Identifiable {
    public let year: Int, title: String, text: String
    /// Roads to show for this moment.
    public let roads: [String]
    public let source: Source
    public var id: String { "\(year)\(title)" }
}

public struct Source: Codable, Sendable, Hashable {
    public let title: String, url: String
}

/// What is known about a road's past, each part with its source.
public struct Story: Codable, Sendable, Hashable {
    public struct Event: Codable, Sendable, Hashable { public let year: Int, text: String }
    /// The one thing to know about the road.
    public let lead: String
    public let text: [String]
    public let dates: [Event]
    public let sources: [Source]
}

public struct Content: Sendable {
    public let cities: [City], collections: [RoadCollection], moments: [Moment], stories: [String: Story]

    public init(folder: URL) throws {
        func read<T: Decodable>(_ name: String, _ type: T.Type) throws -> T { try JSONDecoder().decode(type, from: Data(contentsOf: folder.appendingPathComponent(name))) }
        cities = try read("cities.json", [City].self)
        collections = try read("collections.json", [RoadCollection].self)
        moments = try read("moments.json", [Moment].self)
        stories = try read("stories.json", [String: Story].self)
    }
    public func city(_ id: String) -> City? { cities.first { $0.id == id } }
}

/// Orders in which roads can be ranked. Only measures that are known for every road in the list are used.
public enum Ranking: String, CaseIterable, Sendable, Codable {
    case longest, shortest, states, cities, highest, meets, exits, tolls, climb

    public var title: String {
        switch self {
        case .longest: "Longest"
        case .shortest: "Shortest"
        case .states: "Most states"
        case .cities: "Most big cities"
        case .highest: "Highest"
        case .meets: "Meets the most roads"
        case .exits: "Most exits"
        case .tolls: "Most toll miles"
        case .climb: "Biggest height difference"
        }
    }

    public func value(_ r: Road) -> Double {
        switch self {
        case .longest, .shortest: r.miles
        case .states: Double(r.states.count)
        case .cities: Double(r.bigCities)
        case .highest: r.highestFeet
        case .meets: Double(r.meets)
        case .exits: Double(r.exits)
        case .tolls: r.tollMiles
        case .climb: r.highestFeet - r.lowestFeet
        }
    }

    public func order(_ roads: [Road]) -> [Road] {
        roads.filter { value($0) > 0 }.sorted { a, b in
            let x = value(a), y = value(b)
            return x == y ? a.miles > b.miles : self == .shortest ? x < y : x > y
        }
    }

    /// Exits are only complete enough to count on Interstates.
    public static func all(for kind: RoadKind) -> [Ranking] {
        switch kind {
        case .main: allCases
        case .city: [.longest, .shortest, .meets, .exits, .tolls]
        case .us: [.longest, .shortest, .states, .cities, .highest, .climb]
        default: [.longest, .shortest, .highest]
        }
    }
}
