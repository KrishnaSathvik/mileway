import MilewayKit
import SwiftUI

/// Opens the page for each kind of link.
struct PageView: View {
    let page: Page
    @Environment(AppModel.self) private var app
    var body: some View {
        Group {
            switch page {
            case .road(let id, let part): if let r = app.road(id) { RoadPage(road: r, part: part) }
            case .state(let s): StatePage(code: s)
            case .states: StatesPage()
            case .city(let id): if let c = app.content.city(id) { CityPage(city: c) }
            case .cities: CitiesPage()
            case .town(let t): TownPage(town: t)
            case .kind(let k): KindPage(kind: k)
            case .collections: CollectionsPage()
            case .collection(let id): if let c = app.content.collections.first(where: { $0.id == id }) { CollectionPage(collection: c) }
            case .rankings(let k, let r): RankingsPage(kind: k, ranking: r)
            case .lessons: LessonsPage()
            case .lesson(let id): LessonPage(id: id)
            case .signs: SignsPage()
            case .timeMachine: TimeMachinePage()
            case .ways(let a, let b): WaysPage(from: a, to: b)
            case .crossing(let a, let b): CrossingPage(a: a, b: b)
            case .compare(let ids): CompareScreen(ids: ids)
            case .passport: PassportPage()
            case .list(let id): ListPage(id: id)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// A list of roads with room for a heading above it.
struct RoadList: View {
    let roads: [Road]
    var note: ((Road) -> String?)?
    var figure: ((Road) -> String)?
    @Environment(AppModel.self) private var app
    var body: some View {
        ForEach(roads) { r in
            Button { app.open(.road(r.id)) } label: { RoadRow(road: r, note: note?(r), figure: figure?(r)) }.buttonStyle(QuietPress())
            Rule().padding(.leading, 84)
        }
    }
}

// MARK: States

struct StatesPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 0) {
            PageBar("States")
            ScrollView {
                LazyVStack(spacing: 0) {
                    StatePicker { app.open(.state($0)) }.padding(.horizontal, Look.side).padding(.top, 6).padding(.bottom, 18)
                    ForEach(States.codes, id: \.self) { s in
                        Button { app.open(.state(s)) } label: {
                            HStack(spacing: 14) {
                                Sketch(lines: [], states: [s]).landColors(Look.greenText, Look.greenText).frame(width: 50, height: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(States.name(s)).font(.strong)
                                    Text(Words.count(app.atlas.roads(in: s).count, "road")).font(.small).foregroundStyle(Look.quiet)
                                }
                                Spacer()
                                Icon(.next, size: 18).foregroundStyle(Look.quiet)
                            }
                            .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 9)
                        }
                        .buttonStyle(QuietPress())
                        Rule().padding(.leading, 84)
                    }
                }
                .padding(.bottom, 30)
            }
        }
        .page()
    }
}

struct StatePage: View {
    let code: String
    @Environment(\.dynamicTypeSize) private var size
    @Environment(AppModel.self) private var app
    @State private var kind = RoadKind.main
    @State private var picked: Road?

    private var all: [(road: Road, miles: Double)] { app.atlas.roads(in: code).map { ($0, app.atlas.miles(of: $0, in: code)) }.filter { $0.1 >= 1 } }

    var body: some View {
        let u = Settings.shared.units, all = all, name = States.name(code)
        let box = Self.box(code)
        let row = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
        VStack(spacing: 0) {
            PageBar(name) { KeepButton(item: .init(kind: .state, ref: code), name: name) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RoadMap(shows: MapShows(look: Settings.shared.mapShows.look), picked: picked?.id, view: MapAim(aim: .box(picked.map(\.box).flatMap { Self.overlap($0, box) } ?? box, most: 11), turn: picked == nil ? 0 : 1), covered: UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16),
                            summary: "Map of the highways in \(name)", tapped: { picked = $0 })
                        .frame(height: 330)
                        .overlay(alignment: .bottom) {
                            if let r = picked {
                                Button { app.open(.road(r.id)) } label: { RoadRow(road: r, figure: u.text(app.atlas.miles(of: r, in: code))).padding(.horizontal, -8).background(Look.raised, in: .rect(cornerRadius: 12)).floats() }.buttonStyle(QuietPress()).padding(10)
                            }
                        }
                    let main = all.filter { $0.road.kind.isInterstate }
                    let longest = all.filter { $0.road.kind != .historic }.max { $0.miles < $1.miles }
                    row {
                        if !main.isEmpty {
                            figure(u.number(main.reduce(0) { $0 + $1.miles }), "\(u.word) of Interstate")
                            figure("\(main.count)", main.count == 1 ? "Interstate" : "Interstates")
                        }
                        figure("\(all.count)", all.count == 1 ? "highway in Mileway" : "highways in Mileway")
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Look.side).padding(.top, 20)
                    if code == "AK" { Text("Alaska has four Interstates too, but none of them has a sign, so Mileway leaves them out.").font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 14) }
                    VStack(spacing: 0) {
                        if let longest { Button { app.open(.road(longest.road.id)) } label: { Fact("Longest stretch", "\(longest.road.short), \(u.text(longest.miles))") }.buttonStyle(QuietPress()) }
                        if let top = highest(all.map(\.road)) { Button { app.open(.road(top.road.id)) } label: { Fact("Highest road", "\(top.road.short), \(u.up(top.feet == top.road.highestFeet ? top.road.topFeet : Describe.round10(top.feet)))") }.buttonStyle(QuietPress()) }
                        let only = all.filter { $0.road.states == [code] && $0.road.kind == .main }.map(\.road.short)
                        if !only.isEmpty { Fact(only.count == 1 ? "Interstate only in this state" : "Interstates only in this state", only.prefix(5).joined(separator: ", ")) }
                        let cities = app.content.cities.filter { $0.state == code }
                        if !cities.isEmpty {
                            ForEach(cities) { c in Button { app.open(.city(c.id)) } label: { Fact("City guide", c.name) }.buttonStyle(QuietPress()) }
                        }
                    }
                    .padding(.horizontal, Look.side).padding(.top, 12)

                    Heading("Its highways").padding(.horizontal, Look.side).padding(.top, 32).padding(.bottom, 10)
                    let kinds = RoadKind.allCases.filter { k in all.contains { $0.road.kind == k } }
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(kinds, id: \.self) { k in
                                Button { kind = k } label: { Text("\(k.plural) \(all.filter { $0.road.kind == k }.count)").font(.sign(14.5, .bold)).foregroundStyle(k == shown(kinds) ? .white : Look.ink).padding(.horizontal, 13).frame(minHeight: 38).background(k == shown(kinds) ? Look.asphalt : Look.tint, in: .rect(cornerRadius: 8)) }.buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Look.side)
                    }
                    .scrollIndicators(.hidden).padding(.bottom, 6)
                    let list = all.filter { $0.road.kind == shown(kinds) }.sorted { ($0.road.digits ?? 999, $0.road.id) < ($1.road.digits ?? 999, $1.road.id) }
                    ForEach(list, id: \.road.id) { x in
                        Button { app.open(.road(x.road.id)) } label: { RoadRow(road: x.road, note: x.road.states.count > 1 ? "\(u.text(x.miles)) of its \(u.number(x.road.miles)) are here" : x.road.whereabouts, figure: x.road.states.count == 1 ? u.text(x.miles) : nil) }.buttonStyle(QuietPress())
                        Rule().padding(.leading, 84)
                    }
                    let next = neighbors(all.map(\.road))
                    if !next.isEmpty {
                        Heading("Continues into").padding(.horizontal, Look.side).padding(.top, 32).padding(.bottom, 4)
                        ForEach(next, id: \.0) { n in Button { app.open(.state(n.0)) } label: { Fact(States.name(n.0), "by " + (n.1.count > 4 ? n.1.prefix(3).joined(separator: ", ") + " and \(n.1.count - 3) more" : Words.list(n.1))).padding(.horizontal, Look.side) }.buttonStyle(QuietPress()) }
                    }
                }
                .padding(.bottom, 36)
            }
        }
        .page()
        .foregroundStyle(Look.ink)
    }

    private func shown(_ kinds: [RoadKind]) -> RoadKind { kinds.contains(kind) ? kind : kinds.first ?? .main }
    private func figure(_ v: String, _ n: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(v).font(.sign(28, .heavy, relativeTo: .title)); Text(n).font(.small).foregroundStyle(Look.quiet) }.accessibilityElement(children: .combine)
    }

    static func box(_ code: String) -> [Double] {
        if code == "AK" { return [-168, 55, -131, 70.5] }
        if code == "HI" { return [-160.3, 18.9, -154.8, 22.3] }
        var b = [180.0, 90, -180, -90]
        for p in Outlines.states[code] ?? [] { for c in p { b = [min(b[0], c.lon), min(b[1], c.lat), max(b[2], c.lon), max(b[3], c.lat)] } }
        return b
    }
    private static func overlap(_ a: [Double], _ b: [Double]) -> [Double]? {
        let o = [max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3])]
        return o[0] < o[2] && o[1] < o[3] ? o : nil
    }

    private func highest(_ roads: [Road]) -> (road: Road, feet: Double)? {
        roads.filter { $0.kind != .historic }.compactMap { r -> (road: Road, feet: Double)? in
            if r.states == [code] { return (r, r.highestFeet) }
            guard let d = app.atlas.detail(r) else { return nil }
            let last = Double(d.heights.count - 1)
            var best: Double?
            for part in d.states where part.code == code {
                let a = Int(part.from / r.miles * last), b = Int(part.to / r.miles * last)
                for h in d.heights[max(0, min(a, b))...min(d.heights.count - 1, max(a, b, 0))] { best = max(best ?? h, h) }
            }
            return best.map { (r, $0) }
        }.max { $0.feet < $1.feet }
    }

    /// Neighboring states and the Interstates that lead there.
    private func neighbors(_ roads: [Road]) -> [(String, [String])] {
        var found: [String: [String]] = [:]
        for r in roads where [.main, .us].contains(r.kind) && r.states.count > 1 {
            guard let d = app.atlas.detail(r) else { continue }
            let s = d.states.map(\.code)
            for i in s.indices.dropLast() where !d.isBroken(at: d.states[i].to) {
                let pair = [s[i], s[i + 1]]
                if let k = pair.firstIndex(of: code), !(found[pair[1 - k]] ?? []).contains(r.short) { found[pair[1 - k], default: []].append(r.short) }
            }
        }
        return found.sorted { States.name($0.key) < States.name($1.key) }.map { ($0.key, $0.value.sorted { a, b in a.hasPrefix("I-") && !b.hasPrefix("I-") }) }
    }
}

/// Saves a state or a city.
struct KeepButton: View {
    let item: Keepsakes.Item
    let name: String
    @Environment(AppModel.self) private var app
    var body: some View {
        let on = app.keep.all.has(item.kind, item.ref, on: item.road)
        Button { app.keep.change { $0.toggle(item) } } label: { NamedIcon(.saved, on ? "Saved" : "Save", isFilled: on) }
            .sensoryFeedback(.success, trigger: on) { _, new in new }
            .accessibilityLabel(on ? "Saved. Tap to remove" : "Save \(name)")
    }
}

// MARK: Cities

struct CitiesPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 0) {
            PageBar("Cities")
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 14)], spacing: 22) {
                    ForEach(app.content.cities) { c in Button { app.open(.city(c.id)) } label: { CityTile(city: c) }.buttonStyle(QuietPress()) }
                }
                .padding(Look.side)
            }
        }
        .page()
    }
}

/// A city's highways: first all of them, then one after the other.
struct CityPage: View {
    let city: City
    @Environment(AppModel.self) private var app
    @State private var step: Int?

    var body: some View {
        VStack(spacing: 0) {
            PageBar(step == nil ? city.name : "\(city.name)’s roads") {
                if step == nil { KeepButton(item: .init(kind: .city, ref: city.id), name: city.name) }
                else { Button("Done") { withAnimation(.snappy) { step = nil } }.font(.sign(18, .bold)).foregroundStyle(Look.greenText).frame(minHeight: 44).accessibilityIdentifier("done") }
            }
            if let step { explain(step) } else { all }
        }
        .page()
        .onAppear { if Launch.open == "city", let t = Launch.at.flatMap(Int.init) { step = t - 1 } }
    }

    private func lines(_ now: Int?) -> [MapLine] {
        let ink = UIColor(Color(light: 0x17191A, dark: 0xE9EFEC)), pale = UIColor(Color(light: 0xA3B0A9, dark: 0x5A6B64)), green = UIColor(Color(light: 0x006747, dark: 0x3FB98A))
        // The picked road goes last, so it lies on top.
        return city.steps.indices.sorted { a, b in (a == now ? 1 : 0, b) < (b == now ? 1 : 0, a) }.compactMap { i in
            let s = city.steps[i]
            guard let r = app.road(s.road) else { return nil }
            return MapLine(id: "\(s.road)-\(i == now)-\(now.map { i < $0 } ?? true)", points: app.atlas.line(r).piece(from: s.from, to: s.to), color: i == now ? green : now == nil || i < now! ? ink : pale, width: i == now ? 7 : 3.6, hasPaint: i == now)
        }
    }

    private func marks(_ now: Int?) -> [MapMark] {
        let order = (city.steps.indices.filter { $0 == now } + city.steps.indices.filter { $0 != now }).filter { app.road(city.steps[$0].road) != nil }
        // Signs keep their distance from each other, so they don't pile up downtown.
        let spots = MapMark.apart(order.map { i in (line: app.atlas.line(app.road(city.steps[i].road)!), from: city.steps[i].from, to: city.steps[i].to) })
        return zip(order, spots).map { i, spot in MapMark(at: spot, kind: i == now ? .big : .stop, sign: app.road(city.steps[i].road)!.sign) }
    }

    private func map(_ now: Int?) -> some View {
        RoadMap(shows: MapShows(look: Settings.shared.mapShows.look, kinds: [], signs: false), lines: lines(now), marks: marks(now), view: MapAim(aim: .box(city.box)), covered: UIEdgeInsets(top: 18, left: 14, bottom: 18, right: 14),
                summary: "Map of the highways around \(city.name)" + (now.map { ", with \(city.steps[$0].road) in green" } ?? ""), tapped: { r in if let i = city.steps.firstIndex(where: { $0.road == r?.id }) { withAnimation(.snappy) { step = i } } })
    }

    private var all: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                map(nil).frame(height: 360)
                Text(city.intro).font(.sign(19, .semibold, relativeTo: .title3)).lineSpacing(3).padding(.horizontal, Look.side).padding(.top, 20)
                Button("Explain it road by road") { withAnimation(.snappy) { step = 0 } }.buttonStyle(MainButton()).padding(.horizontal, Look.side).padding(.vertical, 18).accessibilityIdentifier("explain")
                ForEach(city.steps) { s in
                    if let r = app.road(s.road) {
                        Button { app.open(.road(r.id)) } label: { RoadRow(road: r, note: s.role) }.buttonStyle(QuietPress())
                        Rule().padding(.leading, 84)
                    }
                }
            }
            .padding(.bottom, 36)
        }
    }

    private func explain(_ now: Int) -> some View {
        let s = city.steps[now], r = app.road(s.road)
        return VStack(spacing: 0) {
            map(now).padding(.bottom, -30)
            RoadBand(roads: city.steps.compactMap { app.road($0.road) }, picked: Binding(get: { s.road }, set: { id in if let i = city.steps.firstIndex(where: { $0.road == id }) { step = i } })).padding(.bottom, -8)
            VStack(alignment: .leading, spacing: 5) {
                Text("Road \(now + 1) of \(city.steps.count)").font(.sign(15, .bold, relativeTo: .subheadline)).foregroundStyle(Look.greenText)
                Text(s.role).font(.sign(24, .heavy, relativeTo: .title2)).minimumScaleFactor(0.7).lineLimit(2)
                ScrollView { Text(s.text).font(.sign(17.5, .regular)).lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading) }.frame(minHeight: 84, maxHeight: 132).scrollBounceBehavior(.basedOnSize)
                HStack(spacing: 10) {
                    Button { if now > 0 { step = now - 1 } } label: { Icon(.back).frame(width: 52, height: 50).foregroundStyle(now > 0 ? Look.greenText : Look.quiet).overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(now > 0 ? Look.greenText : Look.line, lineWidth: 2) } }.disabled(now == 0).accessibilityLabel("The road before")
                    if now + 1 < city.steps.count {
                        Button { step = now + 1 } label: { HStack { Text("Next: \(app.road(city.steps[now + 1].road)?.short ?? "")").lineLimit(1).minimumScaleFactor(0.7); Spacer(); Icon(.next, size: 20) } }.buttonStyle(MainButton()).accessibilityIdentifier("next-road")
                    } else if let r {
                        Button("Open \(r.short)") { app.open(.road(r.id)) }.buttonStyle(MainButton())
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 14).background(Look.paper)
        }
        .animation(.snappy, value: now)
    }
}

/// A smaller town: the roads that reach it.
struct TownPage: View {
    let town: Atlas.TownEntry
    @Environment(AppModel.self) private var app
    var body: some View {
        let near = app.atlas.roads(near: town.at, within: 12), u = Settings.shared.units
        VStack(spacing: 0) {
            PageBar(town.name)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RoadMap(shows: MapShows(look: Settings.shared.mapShows.look), marks: [MapMark(at: town.at, kind: .end, text: town.name)], view: MapAim(aim: .spot(town.at, zoom: 8.6)), summary: "Map of the roads around \(town.name)", tapped: { if let r = $0 { app.open(.road(r.id)) } }).frame(height: 320)
                    Text(near.isEmpty ? "No highway in Mileway comes within \(u.text(12)) of \(town.name)." : "\(Words.count(near.count, "highway")) within \(u.text(12)) of \(town.name), \(States.name(town.state)).").font(.lead).padding(Look.side)
                    ForEach(near.isEmpty ? Array(app.atlas.roads(near: town.at, within: 60).prefix(5)) : near, id: \.road.id) { n in
                        Button { app.open(.road(n.road.id)) } label: { RoadRow(road: n.road, figure: n.away < 1 ? "In town" : "\(u.text(n.away.rounded())) away") }.buttonStyle(QuietPress())
                        Rule().padding(.leading, 84)
                    }
                }
                .padding(.bottom, 30)
            }
        }
        .page()
    }
}

// MARK: Lists

struct KindPage: View {
    let kind: RoadKind
    @Environment(AppModel.self) private var app
    @State private var state: String?
    var body: some View {
        let u = Settings.shared.units, all = app.atlas.roads.filter { $0.kind == kind && (state == nil || $0.states.contains(state!)) }
        VStack(spacing: 0) {
            PageBar(kind.plural) {
                Menu {
                    Button("Every state") { state = nil }
                    ForEach(States.codes, id: \.self) { s in Button(States.name(s)) { state = s } }
                } label: { HStack(spacing: 4) { Text(state.map(States.name) ?? "All states").font(.sign(15, .bold, relativeTo: .subheadline)); Icon(.down, size: 16) }.foregroundStyle(Look.greenText).frame(minHeight: 44) }
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text(Self.about(kind)).font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.bottom, 10)
                    if all.isEmpty { Text("There are none in \(state.map(States.name) ?? "this list").").font(.lead).padding(Look.side) }
                    RoadList(roads: all, figure: { "\(u.number($0.miles)) \(u.brief)" })
                }
                .padding(.bottom, 30)
            }
        }
        .page()
    }
    static func about(_ k: RoadKind) -> String {
        switch k {
        case .main: "The main roads between cities, with one or two numbers on a red and blue sign. No traffic lights and no crossings."
        case .city: "Three numbers. They branch from a longer Interstate and mostly serve one city."
        case .us: "The older national roads, numbered in 1926. They run through towns as well as around them."
        case .state: "Each state picks its own numbers. These are the bigger ones, built mostly as freeways."
        case .toll: "Roads known by a name where you pay to drive."
        case .scenic: "Roads people drive for the view."
        case .historic: "Roads that are no longer an official highway but still have their own signs."
        }
    }
}

struct CollectionsPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 0) {
            PageBar("Road collections")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(app.content.collections) { c in
                        Button { app.open(.collection(c.id)) } label: { CollectionRow(collection: c) }.buttonStyle(QuietPress()).accessibilityIdentifier("collection-" + c.id)
                        Rule().padding(.leading, 126)
                    }
                }
                .padding(.bottom, 30)
            }
        }
        .page()
    }
}

struct CollectionPage: View {
    let collection: RoadCollection
    @Environment(AppModel.self) private var app
    var body: some View {
        let u = Settings.shared.units
        VStack(spacing: 0) {
            PageBar(collection.title)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let roads = collection.roads.compactMap { app.road($0.road) }
                    Sketch(roads, color: Look.greenText, width: 2.8).aspectRatio(1.62, contentMode: .fit).padding(.horizontal, 12)
                    Text(collection.text).font(.lead).lineSpacing(3).padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 12)
                    ForEach(collection.roads, id: \.road) { e in
                        if let r = app.road(e.road) {
                            Button { app.open(.road(r.id)) } label: { RoadRow(road: r, note: e.note.isEmpty ? nil : e.note, figure: "\(u.number(r.miles)) \(u.brief)") }.buttonStyle(QuietPress())
                            Rule().padding(.leading, 84)
                        }
                    }
                }
                .padding(.bottom, 36)
            }
        }
        .page()
    }
}

struct RankingsPage: View {
    @State var kind: RoadKind
    @State var ranking: Ranking
    @Environment(AppModel.self) private var app
    init(kind: RoadKind, ranking: Ranking) { _kind = State(initialValue: kind); _ranking = State(initialValue: ranking) }

    var body: some View {
        let options = Ranking.all(for: kind), order = ranking.order(app.atlas.roads.filter { $0.kind == kind }), most = order.map(ranking.value).max() ?? 1
        VStack(spacing: 0) {
            PageBar("Records") {
                Menu { ForEach([RoadKind.main, .city, .us, .state, .toll, .scenic], id: \.self) { k in Button(k.plural) { kind = k; if !Ranking.all(for: k).contains(ranking) { ranking = .longest } } } } label: { HStack(spacing: 4) { Text(kind.plural).font(.sign(15, .bold, relativeTo: .subheadline)); Icon(.down, size: 16) }.foregroundStyle(Look.greenText).frame(minHeight: 44) }
                    .accessibilityIdentifier("ranking-kind")
            }
            ScrollViewReader { reader in ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(options, id: \.self) { o in
                        Button { ranking = o } label: { Text(o.title).font(.sign(14.5, .bold)).foregroundStyle(o == ranking ? .white : Look.ink).padding(.horizontal, 13).frame(minHeight: 38).background(o == ranking ? Look.asphalt : Look.tint, in: .rect(cornerRadius: 8)) }.buttonStyle(.plain).accessibilityAddTraits(o == ranking ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Look.side).padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .onAppear { reader.scrollTo(ranking, anchor: .center) } }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(order.enumerated()), id: \.element.id) { i, r in
                        Button { app.open(.road(r.id)) } label: {
                            HStack(spacing: 12) {
                                Text("\(i + 1)").font(.sign(16, .bold)).monospacedDigit().foregroundStyle(Look.quiet).frame(width: 34, alignment: .trailing)
                                SignView(r, height: r.sign.family == "name" ? 19 : 36).scaleEffect(min(1, 48 / ((r.sign.family == "name" ? 19 : 36) * SignArt.shape(r.sign)))).frame(width: 48)
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(alignment: .firstTextBaseline) { Text(r.title).font(.strong).lineLimit(1).minimumScaleFactor(0.7); Spacer(); Text(ranking.figure(r)).font(.strong).monospacedDigit() }
                                    GeometryReader { g in RoundedRectangle(cornerRadius: 2).fill(Look.greenText).frame(width: max(3, g.size.width * ranking.value(r) / most)) }.frame(height: 5)
                                    Text(r.whereabouts).font(.small).foregroundStyle(Look.quiet).lineLimit(1)
                                }
                            }
                            .foregroundStyle(Look.ink).padding(.leading, 8).padding(.trailing, Look.side).padding(.vertical, 11)
                        }
                        .buttonStyle(QuietPress()).accessibilityElement(children: .combine)
                        Rule().padding(.leading, 108)
                    }
                    if let note { Text(note).font(.small).foregroundStyle(Look.quiet).padding(Look.side) }
                }
                .padding(.bottom, 20)
            }
        }
        .page()
    }

    private var note: String? {
        switch ranking {
        case .highest, .climb: "Heights are worked out from land maps and can be off by a few dozen feet."
        case .tolls: "Toll miles are counted from the map. Express lanes you can choose to pay for are left out."
        case .cities: "Counts the biggest cities each road passes, about 100,000 people and up."
        case .exits: "Exits with a letter, such as 12A and 12B, count on their own."
        default: nil
        }
    }
}

// MARK: Between places

struct WaysPage: View {
    let from: Atlas.TownEntry, to: Atlas.TownEntry
    @Environment(AppModel.self) private var app
    @State private var ways: [WayFinder.Way]?
    @State private var picked = 0

    var body: some View {
        let u = Settings.shared.units
        VStack(spacing: 0) {
            PageBar("\(from.name) to \(to.name)")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RoadMap(shows: MapShows(look: Settings.shared.mapShows.look, kinds: [.main], signs: false), lines: lines, marks: [MapMark(at: from.at, kind: .end, text: from.name), MapMark(at: to.at, kind: .end, text: to.name)], view: MapAim(aim: .box(box, most: 11)), covered: UIEdgeInsets(top: 36, left: 40, bottom: 30, right: 40), summary: "Map from \(from.name) to \(to.name)").frame(height: 300)
                    if let ways {
                        if ways.isEmpty {
                            Text("No way found on the highways in Mileway.").font(.lead).padding(Look.side)
                            Text("One of these places may be on an island, or too far from a highway.").font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side)
                        }
                        ForEach(Array(ways.enumerated()), id: \.element.id) { i, w in
                            Button { withAnimation(.snappy) { picked = i } } label: { summary(i, w, u) }.buttonStyle(QuietPress())
                            if i == picked { legs(w, u) }
                            Rule()
                        }
                        if !ways.isEmpty { Text("These are the highways that link the two, not driving directions.").font(.small).foregroundStyle(Look.quiet).padding(Look.side) }
                    } else { HStack(spacing: 12) { ProgressView(); Text("Looking for the roads between them").font(.reading) }.padding(Look.side) }
                }
                .padding(.bottom, 30)
            }
        }
        .page()
        .task {
            let finder = app.finder, a = from.at, b = to.at
            ways = await Task.detached(priority: .userInitiated) { finder.ways(from: a, to: b) }.value
        }
    }

    private var box: [Double] {
        var b = [min(from.at.lon, to.at.lon), min(from.at.lat, to.at.lat), max(from.at.lon, to.at.lon), max(from.at.lat, to.at.lat)]
        for l in lines { for p in l.points { for c in p { b = [min(b[0], c.lon), min(b[1], c.lat), max(b[2], c.lon), max(b[3], c.lat)] } } }
        return b
    }
    private var lines: [MapLine] {
        guard let ways else { return [] }
        let order = ways.indices.filter { $0 != picked } + ways.indices.filter { $0 == picked }
        return order.flatMap { i in ways[i].legs.map { l in
            MapLine(id: "\(i)-\(l.id)-\(i == picked)", points: app.atlas.line(l.road).piece(from: l.from, to: l.to), color: i == picked ? UIColor(Color(light: 0x006747, dark: 0x3FB98A)) : UIColor(Color(light: 0x7E8D86, dark: 0x6F8078)), width: i == picked ? 6 : 3.5)
        } }
    }

    private func summary(_ i: Int, _ w: WayFinder.Way, _ u: Units) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { ForEach(main(w).prefix(5), id: \.id) { SignView($0, height: $0.sign.family == "name" ? 20 : 34) } }
                Text(w.isOneRoad ? "One road all the way" : i == 0 ? "The most direct" : onlyOld(w) ? "On the older US highways" : "Another way").font(.small).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) { Text(u.text(w.miles)).font(.lead); Text(Describe.hours(w.miles, onlyOld(w) ? .us : .main)).font(.small).foregroundStyle(Look.quiet) }
        }
        .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 14)
        .background(alignment: .leading) { if i == picked { Rectangle().fill(Look.greenText).frame(width: 4) } }
        .accessibilityElement(children: .combine).accessibilityAddTraits(i == picked ? .isSelected : [])
    }
    private func onlyOld(_ w: WayFinder.Way) -> Bool { !w.legs.contains { $0.road.kind.isInterstate || $0.road.kind == .toll } }
    /// Roads that matter for the trip, leaving out short links.
    private func main(_ w: WayFinder.Way) -> [Road] {
        var seen = Set<String>()
        let big = w.legs.filter { $0.miles > max(3, w.miles * 0.04) }.map(\.road).filter { seen.insert($0.id).inserted }
        return big.isEmpty ? w.legs.map(\.road) : big
    }

    private func legs(_ w: WayFinder.Way, _ u: Units) -> some View {
        VStack(spacing: 0) {
            ForEach(w.legs) { l in
                Button { app.open(.road(l.road.id)) } label: { RoadRow(road: l.road, note: l.road.isLoop ? "Around \(l.road.place?.name ?? "the city")" : l.direction, figure: u.text(l.miles)) }.buttonStyle(QuietPress())
                Rule().padding(.leading, 84)
            }
        }
        .padding(.bottom, 8)
    }
}

struct CrossingPage: View {
    let a: String, b: String
    @Environment(AppModel.self) private var app
    var body: some View {
        let roads = app.atlas.roads.filter { $0.states.contains(a) && $0.states.contains(b) }
        VStack(spacing: 0) {
            PageBar("\(States.name(a)) and \(States.name(b))")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if roads.isEmpty { Text("No highway in Mileway crosses both states.").font(.lead).padding(Look.side) } else {
                        Sketch(roads, color: Look.greenText, width: 2.6).aspectRatio(1.62, contentMode: .fit).padding(12)
                        Text(Words.count(roads.count, "road crosses", "roads cross") + " both states.").font(.lead).padding(.horizontal, Look.side).padding(.bottom, 10)
                        RoadList(roads: roads, note: { r in "\(Settings.shared.units.text(app.atlas.miles(of: r, in: a))) in \(States.name(a)), \(Settings.shared.units.text(app.atlas.miles(of: r, in: b))) in \(States.name(b))" })
                    }
                }
                .padding(.bottom, 30)
            }
        }
        .page()
    }
}
