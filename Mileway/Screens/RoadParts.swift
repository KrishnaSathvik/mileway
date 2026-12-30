import MilewayKit
import SwiftUI

// MARK: Hills

/// Heights along the road. Slide a finger over it to see any mile.
struct HeightChart: View {
    let road: Road
    let detail: RoadDetail
    @Binding var mile: Double?
    var height: CGFloat = 170

    var body: some View {
        let u = Settings.shared.units
        GeometryReader { box in
            let w = box.size.width, h = box.size.height - 24, top = max(road.highestFeet, 600) * 1.08, low = min(0, road.lowestFeet)
            let y = { (v: Double) in h - (v - low) / (top - low) * h }
            ZStack(alignment: .topLeading) {
                Canvas { c, _ in
                    var p = Path()
                    let n = detail.heights.count
                    p.move(to: CGPoint(x: 0, y: h))
                    for (i, v) in detail.heights.enumerated() { p.addLine(to: CGPoint(x: w * Double(i) / Double(max(n - 1, 1)), y: y(v))) }
                    p.addLine(to: CGPoint(x: w, y: h))
                    p.closeSubpath()
                    c.fill(p, with: .linearGradient(Gradient(colors: [Look.green, Look.green.opacity(0.55)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                    for s in detail.states.dropFirst() {
                        let x = w * s.from / road.miles
                        c.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: h + 6)) }, with: .color(Look.ink.opacity(0.18)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    for s in detail.states where s.miles / road.miles * w > 24 {
                        let share = (s.from + s.to) / 2 / road.miles
                        c.draw(Text(s.code).font(.fixedSign(12, .bold)).foregroundStyle(Look.quiet), at: CGPoint(x: w * CGFloat(share), y: h + 15))
                    }
                    if let mile {
                        let x = w * mile / road.miles, v = detail.height(at: mile, of: road.miles)
                        c.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: h)) }, with: .color(Look.ink), lineWidth: 2)
                        c.fill(Path(ellipseIn: CGRect(x: x - 6, y: y(v) - 6, width: 12, height: 12)), with: .color(Look.paper))
                        c.stroke(Path(ellipseIn: CGRect(x: x - 6, y: y(v) - 6, width: 12, height: 12)), with: .color(Look.ink), lineWidth: 2.5)
                    }
                }
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { mile = min(max($0.location.x / w, 0), 1) * road.miles })
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Heights along \(road.title). Highest \(u.up(road.highestFeet)), lowest \(u.up(road.lowestFeet))")
    }
}

struct GeographyPart: View {
    let road: Road
    let detail: RoadDetail
    @State private var mile: Double?
    @Environment(AppModel.self) private var app

    var body: some View {
        let u = Settings.shared.units, at = mile ?? road.highestMile
        VStack(alignment: .leading, spacing: 0) {
            RoadMap(shows: MapShows(look: .standard, kinds: [], signs: false), picked: road.id, marks: [MapMark(at: app.atlas.line(road).point(at: at), kind: .here)],
                    view: MapAim(aim: .box(road.box, most: 11)), covered: UIEdgeInsets(top: 24, left: 26, bottom: 24, right: 26), isInteractive: false, summary: "Map of \(road.title)")
                .frame(height: 158)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(u.up(mile == nil ? road.topFeet : Describe.round10(detail.height(at: at, of: road.miles)))).font(.sign(28, .heavy, relativeTo: .title)).monospacedDigit()
                        Text(mile == nil ? "The highest point" : "Height here").font(.small).foregroundStyle(Look.quiet)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(u == .miles ? "Mile" : "Kilometer") \(u.number(at.rounded()))").font(.sign(20, .bold, relativeTo: .title3)).monospacedDigit()
                        Text(near(at)).font(.small).foregroundStyle(Look.quiet).multilineTextAlignment(.trailing)
                    }
                }
                .padding(.top, 18).padding(.bottom, 10)
                HeightChart(road: road, detail: detail, mile: $mile)
                Text("Slide your finger over the hills. \(Describe.land(road, detail, u))").font(.reading).foregroundStyle(Look.quiet).padding(.top, 12)

                if detail.states.count > 1 {
                    Heading(u == .miles ? "Miles in each state" : "Kilometers in each state").padding(.top, 32).padding(.bottom, 8)
                    let shares = stateShares, most = shares.map(\.miles).max() ?? 1
                    ForEach(shares, id: \.code) { s in
                        Button { app.open(.state(s.code)) } label: {
                            HStack(spacing: 12) {
                                Text(States.name(s.code)).font(.sign(16, .semibold)).frame(width: 128, alignment: .leading)
                                GeometryReader { g in RoundedRectangle(cornerRadius: 3).fill(Look.asphalt).frame(width: max(3, g.size.width * s.miles / most), height: 14).frame(maxHeight: .infinity) }
                                Text(u.number(s.miles)).font(.sign(16, .bold)).monospacedDigit().frame(minWidth: 44, alignment: .trailing)
                            }
                            .frame(minHeight: 40)
                        }
                        .buttonStyle(QuietPress()).accessibilityElement(children: .combine)
                    }
                }
                if !detail.tolls.isEmpty, road.tollMiles >= 1 {
                    Heading("Tolls").padding(.top, 32).padding(.bottom, 10)
                    GeometryReader { g in
                        Canvas { c, size in
                            c.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 3), with: .color(Look.bar))
                            for t in detail.tolls { c.fill(Path(CGRect(x: size.width * t.lowerBound / road.miles, y: 0, width: max(2, size.width * (t.upperBound - t.lowerBound) / road.miles), height: size.height)), with: .color(Look.green)) }
                        }
                    }
                    .frame(height: 18).accessibilityHidden(true)
                    Text("\(road.tollMiles > road.miles * 0.85 ? "Most of it is a toll road." : "About \(u.text(road.tollMiles.rounded())) of it are toll roads, shown in green.")").font(.reading).foregroundStyle(Look.quiet).padding(.top, 10)
                }
                Heading("Compared with other \(road.kind.pluralInside)").padding(.top, 32).padding(.bottom, 4)
                ForEach(places, id: \.0) { p in
                    Button { app.open(.rankings(road.kind, p.2)) } label: { Fact(p.0, p.1) }.buttonStyle(QuietPress())
                }
                Text("Heights are worked out from land maps and can be off by a few dozen feet.").font(.small).foregroundStyle(Look.quiet).padding(.top, 12)
            }
            .padding(.horizontal, Look.side)
        }
    }

    private func near(_ m: Double) -> String {
        detail.near(m, road).map { "\(abs($0.mile - m) < 3 ? "At" : "Near") \($0.name)" } ?? detail.state(at: m).map { "In \($0.name)" } ?? ""
    }
    private var stateShares: [(code: String, miles: Double)] {
        var order: [String] = [], sum: [String: Double] = [:]
        for s in detail.states { if sum[s.code] == nil { order.append(s.code) }; sum[s.code, default: 0] += s.miles }
        return order.map { ($0, sum[$0]!) }
    }
    private var places: [(String, String, Ranking)] {
        let total = app.atlas.roads.filter { $0.kind == road.kind }.count
        return Ranking.all(for: road.kind).filter { [.longest, .states, .highest, .meets, .tolls].contains($0) }.compactMap { r in
            Describe.rank(road, by: r, in: app.atlas).map { (r.title, "\(Words.place($0)) of \(total)", r) }
        }
    }
}

// MARK: Connections

struct ConnectionsPart: View {
    let road: Road
    let detail: RoadDetail
    @State private var showsAll = false
    @Environment(AppModel.self) private var app

    var body: some View {
        let u = Settings.shared.units
        VStack(alignment: .leading, spacing: 0) {
            if let parent = road.parent.flatMap(app.road) {
                Heading("A branch of \(parent.short)").padding(.top, 24).padding(.bottom, 4)
                Text("The last two numbers say so. \(parent.short) is the main road.").font(.reading).foregroundStyle(Look.quiet).padding(.bottom, 6)
                link(parent)
                let brothers = (app.atlas.detail(parent)?.branches ?? []).filter { $0 != road.id }.compactMap(app.road)
                if !brothers.isEmpty {
                    Text("Other branches of \(parent.short)").font(.strong).padding(.top, 18).padding(.bottom, 8)
                    FamilyRow(roads: brothers)
                }
            }
            let kids = detail.branches.compactMap(app.road)
            if !kids.isEmpty {
                Heading("Branches of \(road.short)").padding(.top, 24).padding(.bottom, 4)
                Text("Roads with three numbers that end in \(String(road.number.filter(\.isNumber).suffix(2))). They go around, through or into the cities on its way.").font(.reading).foregroundStyle(Look.quiet).padding(.bottom, 6)
                ForEach(kids) { link($0) }
            }
            let shared = sharedStretches
            if !shared.isEmpty {
                Heading("Two signs, one road").padding(.top, 32).padding(.bottom, 4)
                Text("On these stretches the road carries another number too.").font(.reading).foregroundStyle(Look.quiet).padding(.bottom, 6)
                ForEach(shared.prefix(showsAll ? 99 : 6), id: \.road.id) { s in
                    link(s.road, note: "Together for \(u.text(s.miles))")
                }
            }
            let main = crossings { $0.kind.isInterstate }, other = crossings { !$0.kind.isInterstate }
            if !main.isEmpty { list("Interstates it meets", main, u) }
            if !other.isEmpty { list("Other highways it meets", other, u) }
            if main.isEmpty && other.isEmpty && kids.isEmpty && road.parent == nil {
                Text("It doesn’t meet any other road in Mileway.").font(.reading).foregroundStyle(Look.quiet).padding(.top, 24)
            }
        }
        .padding(.horizontal, Look.side)
    }

    private func link(_ r: Road, note: String? = nil) -> some View {
        VStack(spacing: 0) {
            Button { app.open(.road(r.id)) } label: { RoadRow(road: r, note: note).padding(.horizontal, -Look.side) }.buttonStyle(QuietPress())
            Rule().padding(.leading, 64)
        }
    }

    @ViewBuilder private func list(_ title: String, _ all: [(road: Road, mile: Double)], _ u: Units) -> some View {
        Heading(title).padding(.top, 32).padding(.bottom, 4)
        ForEach(all.prefix(showsAll || all.count < 12 ? 200 : 8), id: \.road.id) { c in link(c.road, note: "\(near(c.mile)), \(u == .miles ? "mile" : "kilometer") \(u.number(c.mile.rounded()))") }
        if all.count >= 12 && !showsAll { Button("Show all \(all.count)") { withAnimation { showsAll = true } }.buttonStyle(SecondButton()).padding(.top, 12) }
    }

    private func near(_ m: Double) -> String { detail.near(m, road, prefersCities: true).map { "Near \($0.name)" } ?? detail.state(at: m).map { "In \($0.name)" } ?? "On the way" }

    private func crossings(_ fits: (Road) -> Bool) -> [(road: Road, mile: Double)] {
        var seen = Set<String>()
        return detail.meetings.sorted { $0.mile < $1.mile }.compactMap { m in
            guard let r = app.road(m.road), fits(r), seen.insert(r.id).inserted else { return nil }
            return (r, m.mile)
        }
    }
    private var sharedStretches: [(road: Road, miles: Double)] {
        var sum: [String: Double] = [:]
        for s in detail.shared { sum[s.road, default: 0] += s.miles }
        return sum.filter { $0.value >= 1 }.sorted { $0.value > $1.value }.compactMap { k, v in app.road(k).map { ($0, v) } }
    }
}

/// Signs next to each other that open their road.
struct FamilyRow: View {
    let roads: [Road]
    @Environment(AppModel.self) private var app
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(roads) { r in
                    Button { app.open(.road(r.id)) } label: {
                        VStack(spacing: 5) { SignView(r, height: 42); Text(r.place?.name ?? r.states.first.map(States.name) ?? "").font(.sign(12.5, .semibold, relativeTo: .caption)).foregroundStyle(Look.quiet).lineLimit(1) }.frame(maxWidth: 96)
                    }
                    .buttonStyle(QuietPress()).accessibilityLabel("\(r.title), \(r.whereabouts)")
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: Sights

struct SightsPart: View {
    let road: Road
    let detail: RoadDetail
    var isBack = false
    /// Nothing left out, for someone who comes for one saved sight.
    var showsAll = false
    @State private var pick = Pick.all
    @State private var limit = 25
    @Environment(AppModel.self) private var app
    enum Pick: Hashable { case all, parks, crossings }

    private var shown: [RoadDetail.Sight] {
        let fits = detail.sights.filter { s in
            switch pick {
            case .all: showsAll || s.kind != .river || s.size > 0 || detail.sights.count < 60
            case .parks: [.np, .nat, .sp].contains(s.kind)
            case .crossings: [.tunnel, .bridge, .pass, .river].contains(s.kind)
            }
        }
        return isBack ? fits.reversed() : fits
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if detail.sights.isEmpty {
                Text("Nothing to show yet").font(.lead).padding(.top, 28)
                Text("Mileway has no parks, bridges, tunnels or passes on file for this road.").font(.reading).foregroundStyle(Look.quiet).padding(.top, 6)
            } else {
                Choice(options: [(Pick.all, "Everything"), (.parks, "Parks"), (.crossings, "Bridges, tunnels")], value: $pick, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.bottom, 6)
                let all = shown, most = showsAll ? all.count : limit
                if all.isEmpty { Text("None of these along \(road.short).").font(.reading).foregroundStyle(Look.quiet).padding(.top, 16) }
                ForEach(all.prefix(most)) { s in SightRow(sight: s, road: road, states: detail.states(of: s).map(States.name), isBack: isBack); Rule().padding(.leading, 52) }
                if all.count > most { Button("Show \(min(all.count - limit, 40)) more") { limit += 40 }.buttonStyle(SecondButton()).padding(.top, 14) }
                Text("Distances to parks are in a straight line. The drive is longer.").font(.small).foregroundStyle(Look.quiet).padding(.top, 14)
            }
        }
        .padding(.horizontal, Look.side)
        .onChange(of: pick) { limit = 25 }
    }
}

extension RoadDetail.SightKind {
    var glyph: Glyph { switch self { case .np, .nat, .sp: .tree; case .tunnel: .tunnel; case .bridge: .bridge; case .pass: .mountain; case .river: .river } }
    var label: String { switch self { case .np: "National park"; case .nat: "National site"; case .sp: "State park"; case .tunnel: "Tunnel"; case .bridge: "Bridge"; case .pass: "Mountain pass"; case .river: "River" } }
}

extension RoadDetail.Sight {
    /// A battlefield or a house that a state looks after is not a park.
    var label: String { kind == .sp && name.hasSuffix("Historic Site") && !name.contains("Park") ? "State site" : name.contains("Tribal Park") ? "Tribal park" : kind.label }
}

struct SightRow: View {
    let sight: RoadDetail.Sight
    let road: Road
    let states: [String]
    /// Counts the miles from the other end, like the other stops.
    var isBack = false
    @Environment(AppModel.self) private var app

    private var place: String {
        let list = Words.list(states)
        return states.count > 1 && ![.np, .nat, .sp].contains(sight.kind) ? "between \(list)" : "in \(list)"
    }

    var body: some View {
        let u = Settings.shared.units, on = app.keep.all.has(.sight, sight.name, on: road.id), mile = isBack ? road.miles - sight.mile : sight.mile
        HStack(spacing: 14) {
            Icon(sight.kind.glyph, size: 24).foregroundStyle(Look.greenText).frame(width: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(sight.name).font(.strong)
                Text("\(sight.label) \(place)").font(.small).foregroundStyle(Look.quiet)
                Text(sight.isOnTheRoad ? "On the road, \(u == .miles ? "mile" : "kilometer") \(u.number(mile.rounded()))" : "\(u.text(sight.away.rounded())) away from \(u == .miles ? "mile" : "kilometer") \(u.number(mile.rounded()))").font(.small).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
            Button { app.keep.change { $0.toggle(.init(kind: .sight, ref: sight.name, road: road.id, mile: sight.mile)) } } label: { Icon(.saved, size: 20, isFilled: on).frame(width: 44, height: 44) }
                .foregroundStyle(on ? Look.greenText : Look.quiet).accessibilityLabel(on ? "Saved. Tap to remove" : "Save \(sight.name)")
        }
        .padding(.vertical, 11)
    }
}

// MARK: History

/// One year on a piece of road that runs down the page.
struct YearRow: View {
    let event: Story.Event
    let isLast: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(event.year)).font(.sign(20, .heavy, relativeTo: .title3)).foregroundStyle(Look.greenText)
                Text(event.text).font(.reading).lineSpacing(3)
            }
            .padding(.bottom, isLast ? 6 : 20)
        }
        .padding(.leading, 34).frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) {
            ZStack(alignment: .top) {
                Rectangle().fill(Look.asphalt).frame(width: 12)
                Rectangle().fill(.clear).frame(width: 2).overlay { Dashes().stroke(.white, style: StrokeStyle(lineWidth: 1.6, dash: [7, 7])) }
            }
            .padding(.leading, 5).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
    private struct Dashes: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.midX, y: 0)); $0.addLine(to: CGPoint(x: r.midX, y: r.maxY)) } } }
}

struct HistoryPart: View {
    let road: Road
    let detail: RoadDetail
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        let story = app.content.stories[road.id]
        VStack(alignment: .leading, spacing: 0) {
            if let story {
                Heading("Its story").padding(.top, 24)
                Text(story.lead).font(.lead).lineSpacing(3).padding(.top, 10)
                ForEach(story.text, id: \.self) { Text($0).font(.reading).lineSpacing(4).padding(.top, 12) }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(story.dates.indices, id: \.self) { i in YearRow(event: story.dates[i], isLast: i == story.dates.count - 1) }
                }
                .padding(.top, 24)
            } else if road.kind.isInterstate, let year = road.year {
                Heading("Its story").padding(.top, 24)
                Text(road.isOpeningYear ? "Its first part opened in \(String(year))." : "It got its number in \(String(year)).").font(.reading).padding(.top, 12)
            }
            let clues = Numbers.clues(for: road, parent: road.parent.flatMap(app.road))
            if !clues.isEmpty {
                Heading("What the number says").padding(.top, 30).padding(.bottom, 8)
                ForEach(clues) { c in
                    HStack(alignment: .top, spacing: 14) {
                        Text(c.part).font(.fixedSign(17, .heavy)).foregroundStyle(.white).padding(.horizontal, 8).frame(minWidth: 46, minHeight: 34).background(Look.asphalt, in: .rect(cornerRadius: 6))
                        Text(c.says).font(.reading).padding(.top, 5)
                    }
                    .padding(.vertical, 7).accessibilityElement(children: .combine)
                }
                if Numbers.breaksRule(road) { Text("On the map, though, it doesn’t quite follow the rule. A few roads don’t.").font(.reading).foregroundStyle(Look.quiet).padding(.top, 6) }
                Button("How road numbers work") { app.open(.lessons) }.buttonStyle(SecondButton()).padding(.top, 14)
            }
            if !detail.names.isEmpty {
                Heading("Names along the way").padding(.top, 32).padding(.bottom, 4)
                ForEach(detail.names, id: \.name) { n in Fact(n.name, Settings.shared.units.text(n.miles)) }
            }
            if story == nil && clues.isEmpty && detail.names.isEmpty && !(road.kind.isInterstate && road.year != nil) {
                Text("No history yet").font(.lead).padding(.top, 28)
                Text("Mileway only tells what it can check, and it has nothing checked about this road’s past.").font(.reading).foregroundStyle(Look.quiet).padding(.top, 6)
            }
            Heading("Sources").padding(.top, 32).padding(.bottom, 4)
            ForEach(story?.sources ?? [], id: \.url) { s in source(s.title, s.url) }
            // A road with a history names its article already.
            if let page = road.source { if story?.sources.contains(where: { $0.url == page.absoluteString }) != true { source("Length, ends and tolls: \(road.title), Wikipedia", page.absoluteString) } } else if road.kind == .us {
                source("Length: list of US highways, Wikipedia", "https://en.wikipedia.org/wiki/List_of_United_States_Numbered_Highways")
            }
            source("The road’s line, towns and exits: OpenStreetMap contributors, through Overture Maps", "https://www.openstreetmap.org/copyright")
            Text("Checked in December 2026.").font(.small).foregroundStyle(Look.quiet).padding(.top, 12)
        }
        .padding(.horizontal, Look.side)
    }

    private func source(_ title: String, _ url: String) -> some View {
        VStack(spacing: 0) {
            Button { if let u = URL(string: url) { openURL(u) } } label: { HStack { Text(title).font(.sign(15.5, .medium)).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Look.quiet) }.padding(.vertical, 11) }.buttonStyle(QuietPress())
            Rule()
        }
    }
}
