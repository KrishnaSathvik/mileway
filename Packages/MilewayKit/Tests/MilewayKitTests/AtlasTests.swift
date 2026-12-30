import Foundation
@testable import MilewayKit
import Testing

let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../Mileway/Resources/Data").standardized
let atlas = try! Atlas(folder: folder)
let search = Search(atlas)
let finder = try! WayFinder(atlas: atlas, folder: folder)

private func first(_ q: String, _ n: Int = 6) -> [String] {
    search.hits(q).prefix(n).map { switch $0 { case .road(let r): r.id; case .town(let t): t.id; case .state(let s): s; case .between(let a, let b): "\(a.name)>\(b.name)"; case .crossing(let a, let b): "\(a)x\(b)" } }
}

@Suite struct RoadData {
    @Test func everyRoadOpens() throws {
        #expect(atlas.roads.count > 850)
        for r in atlas.roads {
            let d = try #require(atlas.detail(r), "\(r.id)")
            #expect(!d.states.isEmpty, "\(r.id)")
            #expect(abs(d.states.last!.to - r.miles) < 1.5, "\(r.id) \(d.states.last!.to) \(r.miles)")
            #expect(d.heights.count > 1, "\(r.id)")
            let l = atlas.line(r)
            #expect(!l.parts.isEmpty, "\(r.id)")
            #expect(abs(l.parts.last!.miles.last! - r.miles) < 1.5, "\(r.id)")
            for m in d.meetings { #expect(atlas[m.road] != nil, "\(r.id) meets \(m.road)") }
            for s in d.shared { #expect(atlas[s.road] != nil, "\(r.id) shares \(s.road)") }
        }
    }
    @Test func interstate70() throws {
        let r = try #require(atlas["I-70"])
        #expect(r.start == Place(name: "Cove Fort", state: "UT") && r.end == Place(name: "Baltimore", state: "MD"))
        #expect(Int(r.miles.rounded()) == 2172 && r.states.count == 10 && r.isEastWest)
        let l = atlas.line(r), denver = Coordinate(lon: -104.99, lat: 39.74), n = l.nearest(to: denver)
        #expect(abs(n.mile - 506) < 4 && n.away < 5)
        #expect(l.point(at: 0).lon < l.point(at: 2000).lon)
        #expect((45...135).contains(l.heading(at: 900, over: 40)))
        let half = l.piece(from: 100, to: 200)
        #expect(half.count == 1 && half[0].count > 20)
    }
    /// The card on the map names a road that can be seen there.
    @Test func theRoadThatStandsForAPlace() throws {
        func box(_ lon: Double, _ lat: Double, _ size: Double) -> [Double] { [lon - size, lat - size, lon + size, lat + size] }
        let denver = box(-105, 39.75, 0.23)
        #expect(atlas.mainRoad(in: denver)?.id == "I-70")
        #expect(!atlas.line(atlas["I-85"]!).passes(through: denver) && atlas.line(atlas["I-25"]!).passes(through: denver))
        #expect(atlas.mainRoad(in: box(-84.39, 33.75, 0.2)).map { ["I-20", "I-75", "I-85"].contains($0.id) } == true)
        #expect(atlas.mainRoad(in: denver, kinds: [.us])?.kind == .us)
        // Out at sea there is none.
        #expect(atlas.mainRoad(in: box(-70, 30, 0.5)) == nil)
        // A road counts even when none of its bends lie inside.
        for r in atlas.roads where r.kind == .main {
            let c = atlas.line(r).point(at: r.miles / 2)
            #expect(atlas.line(r).passes(through: box(c.lon, c.lat, 0.0005)), "\(r.id)")
        }
    }
    /// A road can pass a park or a bridge that lies across the state line.
    @Test func sightsNameTheirOwnState() throws {
        func states(_ road: String, _ name: String) throws -> [String] {
            let d = try #require(atlas.detail(atlas[road]!)), s = try #require(d.sights.first { $0.name == name }, "\(road) \(name)")
            return d.states(of: s)
        }
        #expect(try states("nj-turnpike", "Independence National Historical Park") == ["PA"])
        #expect(try states("I-57", "Indiana Dunes National Park") == ["IN"])
        #expect(try states("I-90", "Lookout Pass") == ["ID", "MT"])
        #expect(try states("I-70", "Eisenhower Tunnel") == ["CO"])
        // I-74 stops in Ohio and starts again in North Carolina.
        let d = try #require(atlas.detail(atlas["I-74"]!)), ohio = try #require(d.states.first { $0.code == "OH" })
        #expect(d.isBroken(at: ohio.to) && !d.isBroken(at: d.states[0].to))
    }
    @Test func savingWorks() {
        var k = Keepsakes()
        k.toggle(.init(kind: .road, ref: "I-70"))
        #expect(k.has(.road, "I-70"))
        k.setDriven("I-70", true); k.explored("I-80")
        #expect(k.drivenRoads == ["I-70"] && k.exploredRoads == ["I-80"])
        k.setDriven("I-70", false); k.toggle(.init(kind: .road, ref: "I-70"))
        #expect(k.stamps["I-70"] == nil && k.items.isEmpty)
    }
    /// What an older or a newer version wrote still opens, and one broken entry doesn't take the rest with it.
    @Test func savedDataSurvivesAnUpdate() throws {
        let day = "749000000"
        let old = #"{"items":[{"kind":"road","ref":"I-70","added":DAY},{"kind":"sight","ref":"Royal Gorge","road":"US-50","mile":300,"added":DAY},{"kind":"something new","ref":"x","added":DAY}],"stamps":{"I-70":{"explored":DAY},"I-80":{"driven":DAY,"followed":12,"later":true}},"later":[1,2]}"#.replacingOccurrences(of: "DAY", with: day)
        let k = try JSONDecoder().decode(Keepsakes.self, from: Data(old.utf8))
        #expect(k.items.count == 2 && k.has(.road, "I-70") && k.has(.sight, "Royal Gorge", on: "US-50") && !k.has(.sight, "Royal Gorge", on: "I-70"))
        #expect(k.exploredRoads == ["I-70"] && k.drivenRoads == ["I-80"] && k.stamps["I-80"]?.followed == 12)
        let again = try JSONDecoder().decode(Keepsakes.self, from: JSONEncoder().encode(k))
        #expect(again.items.count == 2 && again.stamps.count == 2)
    }
}

@Suite struct Searching {
    @Test func numbers() {
        for q in ["70", "I70", "I-70", "i 70", "Interstate 70", "interstate-70", "the 70"] { #expect(first(q).first == "I-70", "\(q): \(first(q))") }
        let many = first("470", 8)
        for id in ["CO-470", "e470", "I-470-MO", "I-470-KS", "I-470-OH"] { #expect(many.contains(id), "\(id) in \(many)") }
        #expect(first("C-470").first == "CO-470" && first("e470").first == "e470", "\(first("C-470")) \(first("e470"))")
        #expect(first("US 50").first == "US-50" && first("us50").first == "US-50")
        #expect(first("35W").allSatisfy { $0.hasPrefix("I-35W") }, "\(first("35W"))")
    }
    @Test func michigan() {
        for q in ["M-10", "M 10", "MI 10", "Michigan 10"] { #expect(first(q).contains("MI-10"), "\(q): \(first(q))") }
    }
    @Test func names() {
        #expect(first("route 66").contains("route-66"), "\(first("route 66"))")
        #expect(first("pacific coast highway").first == "pch")
        #expect(first("Kansas Turnpike").contains("kansas-turnpike"))
        #expect(first("Denver").contains("Denver, CO"))
        #expect(first("Missouri").first == "MO")
        #expect(first("Saint Louis").contains("St. Louis, MO"), "\(first("Saint Louis"))")
        #expect(first("Chicago to St. Louis").first == "Chicago>St. Louis", "\(first("Chicago to St. Louis"))")
        #expect(first("Colorado and Kansas").first == "COxKS")
        for (name, ids) in Search.nicknames { for id in ids where !id.hasPrefix("I-495-") { #expect(atlas[id] != nil, "\(name) \(id)") } }
    }
    @Test func nonsense() {
        #expect(first("zzzzqqq").isEmpty && first("").isEmpty && first("   ").isEmpty)
    }
}

@Suite struct Ways {
    private func names(_ a: String, _ b: String) -> [[String]] {
        let x = search.towns(a, limit: 1)[0], y = search.towns(b, limit: 1)[0]
        return finder.ways(from: x.at, to: y.at).map { w in w.legs.map { "\($0.road.short) \(Int($0.miles))" } }
    }
    @Test func direct() {
        let a = names("Denver", "Kansas City")
        #expect(a.first?.contains { $0.hasPrefix("I-70 ") } == true, "\(a)")
        let b = names("Chicago", "St. Louis")
        #expect(b.first?.contains { $0.hasPrefix("I-55 ") } == true, "\(b)")
        let c = names("Los Angeles", "New York")
        #expect(!c.isEmpty, "\(c)")
        // I-69 is in pieces. No way may jump from Texas to Kentucky on it.
        #expect(!c.contains { w in w.contains { $0.hasPrefix("I-69 ") } }, "\(c)")
        print("WAYS", a, b, c, names("Seattle", "Miami"), names("Dallas", "Houston"), names("Phoenix", "Denver"))
    }
}

@Suite struct Wording {
    @Test func amounts() {
        #expect(Units.miles.total([3017.3, 469.2, 663.3]) == "4,149 miles" && Units.kilometers.total([100, 100]) == "322 kilometers")
        #expect(Units.miles.text(2171.7) == "2,172 miles" && Units.kilometers.text(100) == "161 kilometers" && Units.miles.text(1) == "1 mile" && Units.miles.text(3.14) == "3.1 miles")
        #expect(Units.miles.up(11158) == "11,158 feet")
        #expect(Words.place(1) == "1st" && Words.place(12) == "12th" && Words.place(23) == "23rd")
        #expect(Words.list(["a", "b", "c"]) == "a, b and c")
    }
    @Test func numbersExplained() {
        let r = atlas["I-470-MO"]!
        let c = Numbers.clues(for: r, parent: atlas[r.parent ?? ""])
        #expect(c.count == 2 && c[0].says.contains("I-70"))
    }
}

@Suite struct WrittenContent {
    @Test func everyRoadInItExists() throws {
        let c = try Content(folder: folder)
        #expect(c.cities.count > 50 && c.collections.count > 10 && c.moments.count > 20 && c.stories.count > 55)
        for x in c.cities { #expect(x.steps.count > 1, "\(x.id)"); for s in x.steps { #expect(atlas[s.road] != nil && s.to > s.from && s.to <= atlas[s.road]!.miles + 1, "\(x.id) \(s.road)") } }
        for x in c.collections { for r in x.roads { #expect(atlas[r.road] != nil, "\(x.id) \(r.road)") } }
        for m in c.moments { for r in m.roads { #expect(atlas[r] != nil, "\(m.year) \(r)") } }
        for (id, s) in c.stories { #expect(atlas[id] != nil && !s.sources.isEmpty, "\(id)") }
        #expect(c.moments.map(\.year) == c.moments.map(\.year).sorted())
    }
    /// Words people should never have to read in the app.
    @Test func plainWords() throws {
        let c = try Content(folder: folder)
        var all: [String] = []
        for x in c.cities { all.append(x.intro); for s in x.steps { all.append(s.role); all.append(s.text) } }
        for x in c.collections { all.append(x.title); all.append(x.text); for r in x.roads { all.append(r.note) } }
        for m in c.moments { all.append(m.title); all.append(m.text) }
        for s in c.stories.values { all.append(s.lead); all += s.text; for d in s.dates { all.append(d.text) } }
        for t in all { for w in ["concurren", "auxiliary", "terminus", "corridor", "decommission", "designat", "controlled-access", "segment", "—", "–"] { #expect(!t.lowercased().contains(w), "\(w) in: \(t)") } }
    }

    @Test func kindsReadWellInsideASentence() {
        #expect(RoadKind.city.pluralInside == "city Interstates")
        #expect(RoadKind.us.pluralInside == "US highways")
        #expect(RoadKind.main.labelInside == "Interstate")
        #expect(RoadKind.scenic.labelInside == "scenic road")
    }

    /// US 191 meets US 163 at its far end in Bluff, not near Kayenta at the other end.
    @Test func placesAreReallyNear() throws {
        let r = try #require(atlas["US-163"]), d = try #require(atlas.detail(r))
        #expect(d.near(63.9, r)?.name == "Bluff, UT")
        #expect(d.near(0.1, r, prefersCities: true)?.name == "Kayenta, AZ")
        for r in atlas.roads {
            guard let d = atlas.detail(r) else { continue }
            for m in d.meetings { if let n = d.near(m.mile, r, prefersCities: true) { #expect(abs(n.mile - m.mile) <= 30, "\(r.id) \(m.road)") } }
        }
    }
}
