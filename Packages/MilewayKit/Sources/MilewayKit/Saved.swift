import Foundation

/// Everything a person keeps in the app. It is one small file on their phone.
public struct Keepsakes: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case road, state, city, sight }
    public struct Item: Codable, Sendable, Hashable, Identifiable {
        public let kind: Kind
        /// Road id, state code, city id, or for a sight the name.
        public let ref: String
        /// For sights: the road they are on and the mile.
        public var road: String?, mile: Double?
        public var added: Date
        /// Two roads can cross the same river, so a sight is known by its road too.
        public var id: String { kind.rawValue + ":" + (kind == .sight ? (road ?? "") + "/" : "") + ref }
        public init(kind: Kind, ref: String, road: String? = nil, mile: Double? = nil, added: Date = .now) {
            (self.kind, self.ref, self.road, self.mile, self.added) = (kind, ref, road, mile, added)
        }
    }
    public struct List: Codable, Sendable, Hashable, Identifiable {
        public var id: UUID, name: String, items: [String]
        public init(name: String) { id = UUID(); self.name = name; items = [] }
    }
    public struct Stamp: Codable, Sendable, Hashable {
        /// First time the road was opened far enough to look around: details, or following it.
        public var explored: Date?
        /// Set by hand.
        public var driven: Date?
        /// How far the person followed the road, in miles.
        public var followed: Double = 0
        public init() {}
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            explored = try? c.decodeIfPresent(Date.self, forKey: .explored)
            driven = try? c.decodeIfPresent(Date.self, forKey: .driven)
            followed = (try? c.decodeIfPresent(Double.self, forKey: .followed)) ?? 0
        }
    }

    public var items: [Item] = []
    public var lists: [List] = []
    public var stamps: [String: Stamp] = [:]
    public var recent: [String] = []
    public var searches: [String] = []
    public init() {}

    /// Reads what an older or a newer version of the app wrote. What it doesn't know is left out, and the rest is kept.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = (try? c.decodeIfPresent([Loose<Item>].self, forKey: .items))?.compactMap(\.value) ?? []
        lists = (try? c.decodeIfPresent([Loose<List>].self, forKey: .lists))?.compactMap(\.value) ?? []
        stamps = (try? c.decodeIfPresent([String: Loose<Stamp>].self, forKey: .stamps))?.compactMapValues(\.value) ?? [:]
        recent = (try? c.decodeIfPresent([String].self, forKey: .recent)) ?? []
        searches = (try? c.decodeIfPresent([String].self, forKey: .searches)) ?? []
    }
    private struct Loose<T: Decodable>: Decodable {
        let value: T?
        init(from decoder: Decoder) throws { value = try? T(from: decoder) }
    }

    public func has(_ kind: Kind, _ ref: String, on road: String? = nil) -> Bool { items.contains { $0.kind == kind && $0.ref == ref && (road == nil || $0.road == road) } }

    public mutating func toggle(_ item: Item) {
        if let i = items.firstIndex(where: { $0.id == item.id }) {
            items.remove(at: i)
            for l in lists.indices { lists[l].items.removeAll { $0 == item.id } }
        } else { items.insert(item, at: 0) }
    }
    public mutating func saw(_ road: String) {
        recent.removeAll { $0 == road }
        recent.insert(road, at: 0)
        recent = Array(recent.prefix(20))
    }
    public mutating func explored(_ road: String, at date: Date = .now) {
        var s = stamps[road] ?? Stamp()
        if s.explored == nil { s.explored = date; stamps[road] = s }
    }
    public mutating func followed(_ road: String, to miles: Double) {
        var s = stamps[road] ?? Stamp()
        s.followed = max(s.followed, miles)
        stamps[road] = s
    }
    public mutating func setDriven(_ road: String, _ driven: Bool, at date: Date = .now) {
        var s = stamps[road] ?? Stamp()
        s.driven = driven ? (s.driven ?? date) : nil
        stamps[road] = s.explored == nil && s.driven == nil && s.followed == 0 ? nil : s
    }
    public mutating func searched(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 1 || t.first?.isNumber == true else { return }
        searches.removeAll { $0.lowercased() == t.lowercased() }
        searches.insert(t, at: 0)
        searches = Array(searches.prefix(8))
    }
    public var exploredRoads: [String] { stamps.filter { $0.value.explored != nil }.sorted { $0.value.explored! > $1.value.explored! }.map(\.key) }
    public var drivenRoads: [String] { stamps.filter { $0.value.driven != nil }.sorted { $0.value.driven! > $1.value.driven! }.map(\.key) }
}
