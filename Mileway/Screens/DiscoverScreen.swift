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

struct DiscoverScreen: View {
    @Environment(AppModel.self) private var app
    @State private var surprise: Road?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Discover").font(.pageTitle).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { app.isSearching = true } label: { Icon(.search).frame(width: 44, height: 44) }.foregroundStyle(Look.ink).accessibilityLabel("Search").accessibilityIdentifier("search-discover")
                }
                .padding(.horizontal, Look.side).padding(.top, 6)
                if let r = surprise { SurpriseRoad(road: r) { withAnimation(.snappy) { surprise = app.randomRoad(besides: r.id) } }.padding(.top, 10) }

                title("Cities and their highways", "Why does one city need so many numbers? Each road, explained.") { app.open(.cities) }
                ScrollView(.horizontal) {
                    HStack(spacing: 12) { ForEach(featured) { c in Button { app.open(.city(c.id)) } label: { CityTile(city: c) }.buttonStyle(QuietPress()) } }.padding(.horizontal, Look.side)
                }
                .scrollIndicators(.hidden)

                title("Roads that belong together", nil, nil)
                ForEach(app.content.collections) { c in
                    Button { app.open(.collection(c.id)) } label: { CollectionRow(collection: c) }.buttonStyle(QuietPress())
                    Rule().padding(.leading, 126)
                }

                title("State by state", nil) { app.open(.states) }
                StatePicker { app.open(.state($0)) }.padding(.horizontal, Look.side)

                title("The longest, the highest, the most states", nil) { app.open(.rankings()) }
                ForEach([(RoadKind.main, Ranking.longest), (.main, .highest), (.main, .states), (.us, .longest), (.main, .shortest)], id: \.1.title) { kind, rank in
                    if let top = rank.order(app.atlas.roads.filter { $0.kind == kind }).first {
                        Button { app.open(.rankings(kind, rank)) } label: { RoadRow(road: top, note: rank == .states ? "\(kind.label) in the most states" : "\(rank.title) \(kind.label)", figure: rank.figure(top)) }.buttonStyle(QuietPress())
                        Rule().padding(.leading, 84)
                    }
                }

                title("Learn to read the road", nil, nil)
                lesson("How road numbers work", "Odd, even, two numbers or three", RoadSign(family: "i", text: "95")) { app.open(.lessons) }
                lesson("Signs and what they mean", "From the red and blue shield to the green ones", RoadSign(family: "us", text: "50")) { app.open(.signs) }
                lesson("How the highways were built", "Slide from 1926 to today", RoadSign(family: "hist", text: "66")) { app.open(.timeMachine) }

                title("Every road by its kind", nil, nil)
                ForEach(RoadKind.allCases.filter { $0 != .historic }, id: \.self) { k in
                    let all = app.atlas.roads.filter { $0.kind == k }
                    Button { app.open(.kind(k)) } label: {
                        HStack(spacing: 14) {
                            if let r = all.max(by: { $0.miles < $1.miles }) { SignView(r, height: r.sign.family == "name" ? 20 : 32).frame(width: 50) }
                            Text(k.plural).font(.strong)
                            Spacer()
                            Text("\(all.count)").font(.strong).foregroundStyle(Look.quiet)
                            Icon(.next, size: 18).foregroundStyle(Look.quiet)
                        }
                        .padding(.horizontal, Look.side).frame(minHeight: 54)
                    }
                    .buttonStyle(QuietPress())
                    Rule().padding(.leading, 84)
                }
            }
            .padding(.bottom, 36)
        }
        .page()
        .onAppear { if surprise == nil { surprise = Launch.open == "discover" ? app.road("US-50") : app.randomRoad() } }
    }

    private var featured: [City] { ["denver", "kansas-city", "chicago", "new-york", "los-angeles", "atlanta", "houston", "washington", "st-louis", "dallas"].compactMap(app.content.city) }

    @ViewBuilder private func title(_ text: String, _ under: String?, _ all: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Heading(text)
                if let all { Button("See all", action: all).font(.sign(15.5, .bold)).foregroundStyle(Look.greenText).fixedSize() }
            }
            if let under { Text(under).font(.sign(15.5, .regular)).foregroundStyle(Look.quiet) }
        }
        .padding(.horizontal, Look.side).padding(.top, 38).padding(.bottom, 12)
    }

    private func lesson(_ title: String, _ under: String, _ sign: RoadSign, _ open: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 14) {
                    SignView(sign, height: 38).frame(width: 50)
                    VStack(alignment: .leading, spacing: 2) { Text(title).font(.strong); Text(under).font(.small).foregroundStyle(Look.quiet) }
                    Spacer(minLength: 0)
                    Icon(.next, size: 18).foregroundStyle(Look.quiet)
                }
                .padding(.horizontal, Look.side).padding(.vertical, 12)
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
                Button(action: again) { HStack(spacing: 8) { Icon(.dice, size: 20); Text("Another") }.font(.strong).padding(.horizontal, 16).frame(minHeight: 50).overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.white, lineWidth: 2) } }.buttonStyle(QuietPress()).accessibilityIdentifier("another")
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

private struct CollectionRow: View {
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
