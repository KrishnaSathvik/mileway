import MilewayKit
import SwiftUI

/// The plain bar on top of pages that are opened from another one.
struct PageBar<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dismiss) private var dismiss
    init(_ title: String, @ViewBuilder trailing: () -> Trailing) { self.title = title; self.trailing = trailing() }

    var body: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: { Icon(.back).frame(width: 44, height: 48) }.accessibilityLabel("Back").accessibilityIdentifier("back")
            Text(title).font(.sign(23, .heavy, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.65).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            trailing
        }
        .foregroundStyle(Look.ink).padding(.leading, 6).padding(.trailing, 12)
        .background(Look.paper)
    }
}
extension PageBar where Trailing == EmptyView { init(_ title: String) { self.init(title) { EmptyView() } } }

/// Six doors, each with a picture of what is behind it. Below them a road by chance and the lists.
struct DiscoverScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var size
    @State private var surprise: Road?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Discover").font(.pageTitle).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { app.isSearching = true } label: { NamedIcon(.search, "Search") }.foregroundStyle(Look.ink).accessibilityLabel("Search").accessibilityIdentifier("search-discover")
                }
                .padding(.leading, Look.side).padding(.trailing, 14).padding(.top, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: size.isAccessibilitySize ? 1 : 2), spacing: 20) {
                    tile("Cities", "\(app.content.cities.count) cities, road by road", .cities) { if let c = app.content.city("kansas-city") { CityDrawing(city: c).padding(4) } }
                    tile("States", "What runs through yours", .states) { Sketch(lines: [], strong: ["CO"]).landColors(Look.bar, Look.land).padding(.horizontal, 6) }
                    tile("Road collections", "Coast to coast, road trips and more", .collections) { Sketch(coast, color: Look.greenText, width: 2.6).landColors(Look.bar, Look.land).padding(.horizontal, 6) }
                    tile("Records", "The longest, the highest and more", .rankings()) { bars }
                    tile("Road numbers", "What they tell you", .lessons) { numbers }
                    tile("Road signs", "What the shapes and colors mean", .signs) { sign }
                }
                .padding(.horizontal, Look.side).padding(.top, 10)

                Heading("Surprise me").padding(.horizontal, Look.side).padding(.top, 38).padding(.bottom, 12)
                if let r = surprise { SurpriseRoad(road: r) { withAnimation(.snappy) { surprise = app.randomRoad(besides: r.id) } } }

                Heading("Through the years").padding(.horizontal, Look.side).padding(.top, 38).padding(.bottom, 4)
                row(RoadSign(family: "hist", text: "66"), "How the highways were built", "Slide from 1926 to today") { app.open(.timeMachine) }

                Heading("All roads").padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 4)
                ForEach(RoadKind.allCases.filter { $0 != .historic }, id: \.self) { k in
                    let all = app.atlas.roads.filter { $0.kind == k }
                    if let r = all.max(by: { $0.miles < $1.miles }) { row(r.sign, k.plural, nil, "\(all.count)") { app.open(.kind(k)) } }
                }
            }
            .padding(.bottom, 36)
        }
        .page()
        .onAppear { if surprise == nil { surprise = Launch.open == "discover" ? app.road("US-50") : app.randomRoad() } }
    }

    private func tile<Picture: View>(_ title: String, _ under: String, _ page: Page, @ViewBuilder _ picture: () -> Picture) -> some View {
        Button { app.open(page) } label: {
            VStack(alignment: .leading, spacing: 8) {
                picture().frame(maxWidth: .infinity).frame(height: 112).background(Look.land).clipShape(.rect(cornerRadius: 12)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.strong)
                    Text(under).font(.small).foregroundStyle(Look.quiet)
                }
                .multilineTextAlignment(.leading)
            }
            .foregroundStyle(Look.ink)
        }
        .buttonStyle(QuietPress()).accessibilityIdentifier("tile-" + title)
    }

    private var coast: [Road] { (app.content.collections.first?.roads ?? []).compactMap { app.road($0.road) } }

    /// Three roads as long as they are, next to each other.
    private var bars: some View {
        let long = Ranking.longest.order(app.atlas.roads.filter { $0.kind == .main }).prefix(3), most = long.first?.miles ?? 1
        return VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(long)) { r in
                HStack(spacing: 8) {
                    SignView(r, height: 24).frame(width: 27)
                    GeometryReader { g in RoundedRectangle(cornerRadius: 3).fill(r == long.first ? Look.greenText : Look.ink).frame(width: g.size.width * r.miles / most) }.frame(height: 14)
                }
            }
        }
        .padding(.horizontal, 14)
    }

    /// An even number runs across, an odd one up and down.
    private var numbers: some View {
        HStack(spacing: 18) {
            VStack(spacing: 7) { SignView(RoadSign(family: "i", text: "70"), height: 46); arrow }
            VStack(spacing: 7) { SignView(RoadSign(family: "i", text: "95"), height: 46); arrow.rotationEffect(.degrees(90)) }
        }
        .foregroundStyle(Look.greenText)
    }
    private var arrow: some View { Image(systemName: "arrow.left.and.right").font(.system(size: 22, weight: .bold)).frame(width: 30, height: 30) }

    private var sign: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text("EXIT 261").font(.fixedSign(11, .heavy)).padding(.horizontal, 8).padding(.vertical, 3).background(Look.green, in: .rect(cornerRadius: 4)).overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(.white, lineWidth: 1).padding(1.5) }.padding(.trailing, 6)
            HStack(spacing: 9) {
                SignView(RoadSign(family: "i", text: "25"), height: 32)
                Text("NORTH").font(.fixedSign(20, .bold))
                Image(systemName: "arrow.up.right").font(.system(size: 19, weight: .heavy))
            }
            .padding(.horizontal, 12).padding(.vertical, 10).background(Look.green, in: .rect(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.white, lineWidth: 1.5).padding(2) }
        }
        .foregroundStyle(.white)
    }

    private func row(_ sign: RoadSign, _ title: String, _ under: String?, _ figure: String? = nil, _ open: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 14) {
                    SignView(sign, height: sign.family == "name" ? 20 : 36).frame(width: 50)
                    VStack(alignment: .leading, spacing: 2) { Text(title).font(.strong); if let under { Text(under).font(.small).foregroundStyle(Look.quiet) } }
                    Spacer(minLength: 0)
                    if let figure { Text(figure).font(.strong).foregroundStyle(Look.quiet) }
                    Icon(.next, size: 18).foregroundStyle(Look.quiet)
                }
                .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 8).frame(minHeight: 54)
            }
            .buttonStyle(QuietPress())
            Rule().padding(.leading, 84)
        }
    }
}

extension Ranking {
    /// The figure shown beside a road in a ranking.
    @MainActor func figure(_ r: Road) -> String {
        let u = Settings.shared.units
        switch self {
        case .longest, .shortest: return "\(u.number(r.miles)) \(u.brief)"
        case .states: return Words.count(r.states.count, "state")
        case .cities: return "\(r.bigCities)"
        case .highest: return "\(u.upNumber(r.topFeet)) \(u == .miles ? "ft" : "m")"
        case .meets, .exits: return "\(self == .meets ? r.meets : r.exits)"
        case .tolls: return "\(u.number(r.tollMiles.rounded())) \(u.brief)"
        case .climb: return "\(u.upNumber(Describe.round10(r.highestFeet - r.lowestFeet))) \(u == .miles ? "ft" : "m")"
        }
    }
}

/// A road picked by chance, on a strip of asphalt.
private struct SurpriseRoad: View {
    let road: Road
    let again: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Sketch(lines: [.init(id: road.id, points: road.outline, color: .white, width: 3.5)], states: road.miles > 260 && !road.states.contains("AK") ? nil : road.states)
                .landColors(Color(hex: 0x2B3431), Color(hex: 0x17191A))
                .frame(height: 176).padding(.top, 14).id(road.id)
            HStack(spacing: 14) {
                SignView(road, height: road.sign.family == "name" ? 28 : 50)
                VStack(alignment: .leading, spacing: 2) {
                    Text(road.title).font(.sign(22, .heavy, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(road.whereabouts).font(.small).foregroundStyle(.white.opacity(0.75)).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.top, 10)
            HStack(spacing: 10) {
                Button("Open this road") { app.open(.road(road.id)) }.buttonStyle(MainButton()).accessibilityIdentifier("open-surprise")
                Button(action: again) { HStack(spacing: 8) { Icon(.dice, size: 20); Text("Another").lineLimit(1).minimumScaleFactor(0.6) }.font(.strong).padding(.horizontal, 16).frame(minHeight: 50).overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.white, lineWidth: 2) } }.buttonStyle(QuietPress()).accessibilityIdentifier("another")
            }
            .padding(16)
        }
        .foregroundStyle(.white)
        .background(Look.asphalt, in: .rect(cornerRadius: 14))
        .padding(.horizontal, 12)
    }
}

extension Sketch {
    func landColors(_ land: Color, _ border: Color) -> Sketch { var s = self; s.land = land; s.border = border; return s }
}

/// A city as a small drawing of its highways.
struct CityTile: View {
    let city: City
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CityDrawing(city: city).frame(width: 164, height: 150).background(Look.land, in: .rect(cornerRadius: 12)).clipShape(.rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 1) {
                Text(city.name).font(.strong)
                Text("\(city.steps.count) highways").font(.small).foregroundStyle(Look.quiet)
            }
        }
        .foregroundStyle(Look.ink)
        .accessibilityElement(children: .combine)
    }
}

struct CityDrawing: View {
    let city: City
    @Environment(AppModel.self) private var app
    var body: some View {
        let lines = city.steps.reversed().compactMap { s in app.road(s.road).map { r in
            Sketch.Line(id: s.id, points: app.atlas.line(r).piece(from: s.from, to: s.to), color: r.kind == .main ? Look.ink : r.kind == .city || r.kind == .toll ? Look.greenText : Look.quiet, width: r.kind == .main ? 3.6 : r.kind == .us || r.kind == .state ? 1.8 : 3)
        } }
        Sketch(lines: lines, states: [], box: city.box)
    }
}

struct CollectionRow: View {
    let collection: RoadCollection
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 14) {
            Sketch(collection.roads.compactMap { app.road($0.road) }, color: Look.greenText, width: 1.8).frame(width: 92, height: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(collection.title).font(.strong).multilineTextAlignment(.leading)
                Text("\(collection.roads.count) roads").font(.small).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
            Icon(.next, size: 18).foregroundStyle(Look.quiet)
        }
        .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

/// The country, where each state can be tapped.
struct StatePicker: View {
    let pick: (String) -> Void
    var body: some View {
        GeometryReader { g in
            Sketch(lines: []).landColors(Look.bar, Look.paper)
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { t in if let s = Self.state(at: t.location, in: g.size) { pick(s) } })
        }
        .aspectRatio(1.62, contentMode: .fit)
        .overlay(alignment: .bottomLeading) { Text("Tap a state").font(.small).foregroundStyle(Look.quiet) }
        .accessibilityHidden(true)
    }

    private static func state(at p: CGPoint, in size: CGSize) -> String? {
        let b = [-124.8, 24.4, -66.9, 49.4], k = cos((b[1] + b[3]) / 2 * .pi / 180), w = (b[2] - b[0]) * k, h = b[3] - b[1], s = min((size.width - 8) / w, (size.height - 8) / h)
        let c = Coordinate(lon: b[0] + (p.x - (size.width - w * s) / 2) / s / k, lat: b[3] - (p.y - (size.height - h * s) / 2) / s)
        return Outlines.lower48.first { code in (Outlines.states[code] ?? []).contains { inside(c, $0) } }
    }
    private static func inside(_ c: Coordinate, _ ring: [Coordinate]) -> Bool {
        var hit = false, j = ring.count - 1
        for i in ring.indices {
            if (ring[i].lat > c.lat) != (ring[j].lat > c.lat), c.lon < (ring[j].lon - ring[i].lon) * (c.lat - ring[i].lat) / (ring[j].lat - ring[i].lat) + ring[i].lon { hit.toggle() }
            j = i
        }
        return hit
    }
}
