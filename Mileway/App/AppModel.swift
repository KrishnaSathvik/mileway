import MilewayKit
import Network
import SwiftUI

enum AppTab: String, CaseIterable { case atlas, discover, compare, saved
    /// The first tab was called Atlas once. Tests and saved switches still know it by that name.
    var title: String { self == .atlas ? "Map" : rawValue.capitalized }
    var glyph: Glyph { switch self { case .atlas: .atlas; case .discover: .discover; case .compare: .compare; case .saved: .saved } }
}

enum RoadPart: String, CaseIterable, Hashable { case overview, journey, geography, connections, history, sights
    /// The five parts with a name on the page. The sights are among the stops.
    static let named: [RoadPart] = [.overview, .journey, .geography, .connections, .history]
    var title: String {
        switch self {
        case .overview: "Overview"
        case .journey: "Stops"
        case .geography: "Hills"
        case .connections: "Connections"
        case .sights: "Sights"
        case .history: "History"
        }
    }
}

/// Every page that can be opened from another one.
enum Page: Hashable {
    case road(String, RoadPart = .overview)
    case state(String), states
    case city(String), cities
    case town(Atlas.TownEntry)
    case kind(RoadKind)
    case collections, collection(String)
    case rankings(RoadKind = .main, Ranking = .longest)
    case lessons, lesson(String), signs, timeMachine
    case ways(Atlas.TownEntry, Atlas.TownEntry), crossing(String, String)
    case compare([String])
    case passport, list(UUID)
}

struct FollowRequest: Identifiable, Hashable { let road: String; var mile = 0.0; var isReversed = false; var id: String { road } }

@MainActor @Observable final class AppModel {
    let atlas: Atlas
    let search: Search
    let content: Content
    let finder: WayFinder
    let keep = Keeper()
    let here = Whereabouts()

    var tab = AppTab.atlas
    var paths: [AppTab: [Page]] = [:]
    var follow: FollowRequest?
    var poster: Road?
    var isSearching = false
    var comparing: [String] = []
    var hidesTabs = false
    private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    init() {
        // All of this ships inside the app, so it can only be missing if the app itself is broken.
        let folder = Bundle.main.resourceURL!
        atlas = try! Atlas(folder: folder)
        content = try! Content(folder: folder)
        finder = try! WayFinder(atlas: atlas, folder: folder)
        search = Search(atlas)
        // Someone who used Mileway before there was a welcome screen has been welcomed already.
        if Settings.shared.startedOn == nil, Launch.open != "welcome", keep.all != Keepsakes() || Settings.shared.knowsBand { Settings.shared.startedOn = .distantPast }
        if Launch.isOffline { isOnline = false; return }
        monitor.pathUpdateHandler = { [weak self] path in
            let ok = path.status != .unsatisfied
            Task { @MainActor in if self?.isOnline != ok { self?.isOnline = ok } }
        }
        monitor.start(queue: .global(qos: .utility))
    }

    func open(_ page: Page) { paths[tab, default: []].append(page) }
    /// Adds a road to the comparison, up to three, and goes there.
    func compare(with road: Road) {
        if !comparing.contains(road.id) { comparing = Array((comparing + [road.id]).suffix(3)) }
        paths[.compare] = []
        tab = .compare
    }
    func road(_ id: String) -> Road? { atlas[id] }

    /// On the first day the map opens with the road that crosses the most of the country and the highest mountains.
    var isFirstDay: Bool { Settings.shared.startedOn.map(Calendar.current.isDateInToday) ?? true }

    /// The same road all day, a different one tomorrow.
    var todaysRoad: Road {
        if isFirstDay, let first = atlas["I-70"] { return first }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        let famous = atlas.roads.filter { $0.kind == .main && $0.miles > 250 }
        return famous[(day * 7 + 3) % famous.count]
    }
    func randomRoad(besides id: String? = nil) -> Road {
        atlas.roads.filter { $0.id != id && ($0.kind != .state || $0.miles > 60) && $0.miles > 8 }.randomElement() ?? atlas.roads[0]
    }
}

/// Reads and writes what the person keeps.
@MainActor @Observable final class Keeper {
    private(set) var all: Keepsakes
    private let file: URL

    init() {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appending(path: "keepsakes.json")
        if Launch.resets { try? FileManager.default.removeItem(at: file) }
        if let data = try? Data(contentsOf: file) {
            if let saved = try? JSONDecoder().decode(Keepsakes.self, from: data) { all = saved } else {
                // Never write over a file that can't be read. It is put aside, so that a later version may still save it.
                try? FileManager.default.moveItem(at: file, to: folder.appending(path: "keepsakes-\(Int(Date.now.timeIntervalSince1970)).json"))
                all = Keepsakes()
            }
        } else { all = Keepsakes() }
        if Launch.isExample { all = Self.example }
    }

    func change(_ edit: (inout Keepsakes) -> Void) {
        edit(&all)
        try? JSONEncoder().encode(all).write(to: file, options: .atomic)
    }
    func has(_ road: Road) -> Bool { all.has(.road, road.id) }
    func toggle(_ road: Road) { change { $0.toggle(.init(kind: .road, ref: road.id)) } }
    func eraseAll() { change { $0 = Keepsakes() } }

    private static var example: Keepsakes {
        var k = Keepsakes()
        let day = 86_400.0, now = Date.now
        for (i, r) in ["I-70", "US-50", "blue-ridge", "I-90", "pch"].enumerated() { k.items.append(.init(kind: .road, ref: r, added: now - Double(i) * day)) }
        k.items += [.init(kind: .state, ref: "CO", added: now - 6 * day), .init(kind: .city, ref: "denver", added: now - 7 * day), .init(kind: .sight, ref: "Eisenhower Tunnel", road: "I-70", mile: 445.7, added: now - 8 * day)]
        var l = Keepsakes.List(name: "Roads I want to drive")
        l.items = ["road:US-50", "road:blue-ridge", "road:pch"]
        k.lists = [l]
        for (i, r) in ["I-70", "I-90", "US-50", "I-25", "I-80", "I-35", "pch", "US-6", "I-5", "route-66", "I-435", "e470"].enumerated() { k.explored(r, at: now - Double(i) * day * 2) }
        for (i, r) in ["I-70", "I-25", "I-435", "US-54", "I-44", "I-35"].enumerated() { k.setDriven(r, true, at: now - Double(i + 3) * day * 20) }
        k.recent = ["I-70", "US-50", "I-90", "e470", "I-25", "US-6"]
        k.searches = ["470", "Denver", "Route 66", "Chicago to St. Louis"]
        return k
    }
}
