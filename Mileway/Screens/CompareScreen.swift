import MilewayKit
import SwiftUI

/// Up to three roads next to each other.
struct CompareScreen: View {
    /// Set when opened as a page. The tab itself keeps its own choice.
    let ids: [String]
    @Environment(AppModel.self) private var app
    @State private var isPicking = false
    @State private var swapping: String?

    private var isTab: Bool { ids.isEmpty }
    private var roads: [Road] { (isTab ? app.comparing : ids).compactMap(app.road) }

    static func color(_ i: Int) -> Color { [Look.greenText, Look.ink, Color(light: 0x9A4A12, dark: 0xE59A5E)][i % 3] }

    var body: some View {
        let roads = roads
        VStack(spacing: 0) {
            if isTab {
                HStack {
                    Text("Compare").font(.pageTitle).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !roads.isEmpty { Button("Start over") { withAnimation(.snappy) { app.comparing = [] } }.font(.sign(16, .bold)).foregroundStyle(Look.greenText).frame(minHeight: 44).accessibilityIdentifier("start-over") }
                }
                .padding(.horizontal, Look.side).padding(.top, 6)
            } else { PageBar(Words.list(roads.map(\.short))) }
            ScrollView {
                if roads.count > 1 { CompareResult(roads: roads, canChange: isTab, add: { swapping = nil; isPicking = true }, remove: { r in withAnimation(.snappy) { app.comparing.removeAll { $0 == r.id } } }) }
                else { start(roads) }
            }
        }
        .page()
        .sheet(isPresented: $isPicking) {
            RoadPicker(title: roads.isEmpty ? "Pick a road" : "Pick another road", taken: roads.map(\.id)) { r in withAnimation(.snappy) { app.comparing = Array((app.comparing + [r.id]).prefix(3)) } }
        }
        .onAppear { if Launch.open == "pick", isTab { isPicking = true } }
    }

    private func start(_ roads: [Road]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Put two or three roads side by side: how long they are, how high they climb and where they meet.").font(.reading).lineSpacing(3).padding(.horizontal, Look.side).padding(.top, 6)
            HStack(spacing: 10) {
                ForEach(0..<3) { i in
                    if i < roads.count {
                        let r = roads[i]
                        VStack(spacing: 9) { SignView(r, height: r.sign.family == "name" ? 26 : 48); Text(r.short).font(.small).lineLimit(1).minimumScaleFactor(0.7) }
                            .padding(6).frame(maxWidth: .infinity, minHeight: 128).background(Look.tint, in: .rect(cornerRadius: 12))
                            .overlay(alignment: .topTrailing) { Button { withAnimation(.snappy) { app.comparing.removeAll { $0 == r.id } } } label: { Icon(.close, size: 15).frame(width: 40, height: 40) }.foregroundStyle(Look.quiet).accessibilityLabel("Remove \(r.title)") }
                    } else {
                        Button { isPicking = true } label: {
                            VStack(spacing: 9) { Icon(.plus, size: 26); Text(i == 0 ? "First road" : i == 1 ? "Second road" : "Third, if you like").font(.sign(14.5, .bold, relativeTo: .subheadline)).multilineTextAlignment(.center) }
                                .foregroundStyle(Look.greenText).padding(6).frame(maxWidth: .infinity, minHeight: 128)
                                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.greenText, style: StrokeStyle(lineWidth: 2, dash: i == 2 ? [7, 6] : [])) }
                        }
                        .buttonStyle(QuietPress()).accessibilityIdentifier("add-\(i)")
                    }
                }
            }
            .padding(.horizontal, Look.side).padding(.top, 20)
            Heading("Try these").padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 4)
            ForEach([(["I-70", "I-80"], "Two ways across the Rockies"), (["I-90", "US-20"], "The longest Interstate and the longest road"), (["I-5", "US-101", "pch"], "Three ways along the Pacific"), (["I-95", "US-1"], "New and old down the East Coast"), (["route-66", "I-40", "I-44"], "Route 66 and what replaced it"), (["I-435", "I-275-IN", "I-285-GA"], "Rings around three cities")], id: \.1) { ids, text in
                Button { withAnimation(.snappy) { app.comparing = ids } } label: {
                    HStack(spacing: 14) {
                        HStack(spacing: 5) { ForEach(ids.compactMap(app.road)) { SignView($0, height: ids.contains { $0.count > 5 && $0.hasPrefix("I-") } ? 27 : 32) } }.frame(width: 118, alignment: .leading)
                        Text(text).font(.strong).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Icon(.next, size: 18).foregroundStyle(Look.quiet)
                    }
                    .foregroundStyle(Look.ink).padding(.horizontal, Look.side).frame(minHeight: 66)
                }
                .buttonStyle(QuietPress()).accessibilityIdentifier("pair-" + ids[0])
                Rule().padding(.leading, Look.side)
            }
        }
        .padding(.bottom, 36)
    }
}

private struct CompareResult: View {
    let roads: [Road]
    let canChange: Bool
    let add: () -> Void
    let remove: (Road) -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        let u = Settings.shared.units
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(roads.indices, id: \.self) { i in
                    let r = roads[i]
                    VStack(spacing: 8) {
                        Button { app.open(.road(r.id)) } label: { VStack(spacing: 8) { SignView(r, height: r.sign.family == "name" ? 24 : 46).frame(height: 46); Capsule().fill(CompareScreen.color(i)).frame(width: 44, height: 6) } }.buttonStyle(QuietPress()).accessibilityLabel(r.title)
                        if canChange { Button("Remove") { remove(r) }.font(.small).foregroundStyle(Look.quiet).frame(minHeight: 34).accessibilityLabel("Remove \(r.title)") }
                    }
                    .frame(maxWidth: .infinity)
                }
                if roads.count < 3, canChange { Button(action: add) { VStack(spacing: 6) { Icon(.plus, size: 24); Text("Add one").font(.sign(14.5, .bold)) }.foregroundStyle(Look.greenText).frame(maxWidth: .infinity, minHeight: 62) }.buttonStyle(QuietPress()).accessibilityIdentifier("add-third") }
            }
            .padding(.horizontal, 12).padding(.top, 12)
            RoadMap(shows: MapShows(look: Settings.shared.mapShows.look, kinds: [], signs: false), lines: lines, marks: marks, view: MapAim(aim: .box(box, most: 11), turn: roads.count), covered: UIEdgeInsets(top: 26, left: 26, bottom: 26, right: 26), isInteractive: false,
                    summary: "Map of \(Words.list(roads.map(\.title)))")
                .frame(height: 250).id(roads.map(\.id)).padding(.top, 8)

            Text(summary(u)).font(.lead).lineSpacing(3).padding(.horizontal, Look.side).padding(.top, 20)

            Heading("How long").padding(.horizontal, Look.side).padding(.top, 30).padding(.bottom, 10)
            bars { $0.miles } text: { u.text($0.miles) }
            Heading("How high").padding(.horizontal, Look.side).padding(.top, 30)
            Text("All drawn to the same height, so you can see which one climbs more.").font(.small).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 12)
            heights(u)

            Heading("Side by side").padding(.horizontal, Look.side).padding(.top, 30).padding(.bottom, 4)
            VStack(spacing: 0) {
                row("Starts in") { $0.isLoop ? "A full circle" : $0.start?.short ?? "" }
                row("Ends in") { $0.isLoop ? "A full circle" : $0.end?.short ?? "" }
                row("States") { "\($0.states.count)" }
                row("Big cities") { "\($0.bigCities)" }
                row("Highest point") { u.up($0.topFeet) }
                row("Tolls") { $0.tollMiles >= 1 ? u.text($0.tollMiles.rounded()) : $0.pay == "bridge" ? "On a bridge" : $0.pay == "lanes" ? "Fast lanes" : $0.pay == "part" ? "A part" : "None known" }
                row("Driving time, no stops") { Describe.hours($0.miles, $0.kind) }
            }
            .padding(.horizontal, Look.side)
            together(u)
        }
        .padding(.bottom, 40)
    }

    private var box: [Double] { roads.reduce([180.0, 90, -180, -90]) { b, r in [min(b[0], r.box[0]), min(b[1], r.box[1]), max(b[2], r.box[2]), max(b[3], r.box[3])] } }
    private var lines: [MapLine] {
        roads.indices.map { i in MapLine(id: "\(roads[i].id)-c\(i)", points: app.atlas.line(roads[i]).parts.map(\.points), color: UIColor(CompareScreen.color(i)), width: 5) }
    }
    private var marks: [MapMark] {
        roads.indices.map { i in MapMark(at: app.atlas.line(roads[i]).point(at: roads[i].miles * [0.3, 0.7, 0.5][i % 3]), kind: .big, sign: roads[i].sign) }
    }

    /// The first thing a person would want to know.
    private func summary(_ u: Units) -> String {
        let long = roads.max { $0.miles < $1.miles }!, next = roads.filter { $0 != long }.max { $0.miles < $1.miles }!
        let high = roads.max { $0.highestFeet < $1.highestFeet }!
        let gap = long.miles - next.miles
        let first = gap < 5 ? "\(long.short) and \(next.short) are about the same length." : "\(long.short) is \(u.text(gap)) longer than \(next.short)."
        return first + (high == long ? " It also climbs higher." : " \(high.short) climbs higher.")
    }

    private func bars(_ value: @escaping (Road) -> Double, text: @escaping (Road) -> String) -> some View {
        let top = roads.map(value).max() ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            ForEach(roads.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(roads[i].short).font(.strong); Spacer(); Text(text(roads[i])).font(.strong) }
                    GeometryReader { g in
                        let w = max(10, g.size.width * value(roads[i]) / top)
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3).fill(CompareScreen.color(i)).frame(width: w)
                            Path { $0.move(to: CGPoint(x: 6, y: 8)); $0.addLine(to: CGPoint(x: max(6, w - 6), y: 8)) }.stroke(Look.paper, style: StrokeStyle(lineWidth: 1.8, dash: [9, 8]))
                        }
                    }
                    .frame(height: 16)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Look.side)
    }

    private func heights(_ u: Units) -> some View {
        let top = max(roads.map(\.highestFeet).max() ?? 1, 600), long = roads.map(\.miles).max() ?? 1
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(roads.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 3) {
                    Canvas { c, size in
                        guard let h = app.atlas.detail(roads[i])?.heights, h.count > 1 else { return }
                        let w = max(24, size.width * roads[i].miles / long)
                        let p = Path { p in
                            p.move(to: CGPoint(x: 0, y: size.height))
                            for (k, v) in h.enumerated() { p.addLine(to: CGPoint(x: w * Double(k) / Double(h.count - 1), y: size.height - max(1, max(v, 0) / top * (size.height - 4)))) }
                            p.addLine(to: CGPoint(x: w, y: size.height)); p.closeSubpath()
                        }
                        c.fill(p, with: .color(CompareScreen.color(i)))
                    }
                    .frame(height: 66)
                    Rule()
                    HStack { Text(roads[i].short).font(.small); Spacer(); Text("up to \(u.up(roads[i].topFeet))").font(.small).foregroundStyle(Look.quiet) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Look.side)
    }

    private func row(_ name: String, _ value: @escaping (Road) -> String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.small).foregroundStyle(Look.quiet)
            HStack(alignment: .top, spacing: 10) {
                ForEach(roads.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: 7) { Capsule().fill(CompareScreen.color(i)).frame(width: 4, height: 18); Text(value(roads[i])).font(.sign(16.5, .bold)) }.frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .ignore).accessibilityLabel("\(roads[i].short): \(value(roads[i]))")
                }
            }
            Rule().padding(.top, 7)
        }
        .padding(.top, 10)
    }

    /// States they have in common, and where they meet.
    @ViewBuilder private func together(_ u: Units) -> some View {
        let common = roads.dropFirst().reduce(roads[0].states) { a, r in a.filter { s in r.states.contains(s) } }
        Heading("Where they meet").padding(.horizontal, Look.side).padding(.top, 32).padding(.bottom, 6)
        VStack(alignment: .leading, spacing: 0) {
            Fact("States in common", common.isEmpty ? "None" : common.count > 5 ? "\(common.count)" : common.map(States.name).joined(separator: ", "))
            ForEach(pairs, id: \.self) { p in
                let a = roads[p[0]], b = roads[p[1]]
                Fact("\(a.short) and \(b.short)", meeting(a, b, u))
            }
        }
        .padding(.horizontal, Look.side)
    }
    private var pairs: [[Int]] { roads.count == 3 ? [[0, 1], [0, 2], [1, 2]] : [[0, 1]] }
    private func meeting(_ a: Road, _ b: Road, _ u: Units) -> String {
        guard let d = app.atlas.detail(a) else { return "" }
        let shared = d.shared.filter { $0.road == b.id }.reduce(0) { $0 + $1.miles }
        if shared >= 1 { return "Share \(u.text(shared.rounded())) of road" }
        let at = d.meetings.filter { $0.road == b.id }.compactMap { app.atlas.town(near: app.atlas.line(a).point(at: $0.mile), within: 40)?.name }
        var seen = Set<String>()
        let places = at.filter { seen.insert($0).inserted }
        if places.isEmpty { return "Never meet" }
        return places.count > 3 ? "Meet \(places.count) times" : "Meet near \(Words.list(places))"
    }
}

/// Search for a road and pick it. Used by Compare and by lists.
struct RoadPicker: View {
    let title: String
    let taken: [String]
    /// Lists take several roads in a row, so the sheet stays open.
    var staysOpen = false
    let pick: (Road) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        let found: [Road] = text.isEmpty ? suggestions : app.search.hits(text, near: app.here.at).compactMap { if case .road(let r) = $0 { r } else { nil } }
        VStack(alignment: .leading, spacing: 0) {
            SheetTop(title)
            HStack(spacing: 10) {
                Icon(.search, size: 20).foregroundStyle(Look.quiet)
                TextField("", text: $text, prompt: Text("Number or name").foregroundStyle(Look.quiet)).font(.sign(18, .semibold)).autocorrectionDisabled().submitLabel(.done).accessibilityLabel("Search").accessibilityIdentifier("picker-field")
                if !text.isEmpty { Button { text = "" } label: { Icon(.close, size: 16).frame(width: 40, height: 40) }.foregroundStyle(Look.ink).accessibilityLabel("Clear") }
            }
            .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 50).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.horizontal, Look.side).padding(.vertical, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if text.isEmpty { Text(app.keep.all.recent.isEmpty ? "Well-known roads" : "Roads you looked at").font(.strong).padding(.horizontal, Look.side).padding(.top, 12).padding(.bottom, 2) }
                    if found.isEmpty { VStack(alignment: .leading, spacing: 5) { Text("No road like that").font(.lead); Text("Try the number on the sign, such as 70, or a name such as Route 66.").font(.reading).foregroundStyle(Look.quiet) }.padding(Look.side) }
                    ForEach(found) { r in
                        let isTaken = taken.contains(r.id)
                        Button { pick(r); if !staysOpen { dismiss() } } label: { RoadRow(road: r, figure: isTaken ? "Added" : nil, showsArrow: false).opacity(isTaken ? 0.5 : 1) }.buttonStyle(QuietPress()).disabled(isTaken).accessibilityIdentifier("pick-" + r.id)
                        Rule().padding(.leading, 84)
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .page()
        .presentationDragIndicator(.visible)
    }

    private var suggestions: [Road] {
        var seen = Set<String>()
        return (app.keep.all.recent + ["I-70", "I-80", "I-90", "I-95", "I-10", "I-5", "I-40", "route-66", "US-50", "US-1", "pch", "blue-ridge"]).filter { seen.insert($0).inserted }.compactMap(app.road).prefix(16).map { $0 }
    }
}
