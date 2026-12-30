import MilewayKit
import SwiftUI

/// Everything about one road.
struct RoadPage: View {
    let road: Road
    @State var part: RoadPart
    @State private var isBack = false
    /// The stops open with the list of sights, for example from a saved one.
    @State private var opensSights: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    init(road: Road, part: RoadPart) {
        self.road = road
        _opensSights = State(initialValue: part == .sights)
        _part = State(initialValue: part == .sights ? .journey : part)
    }

    var body: some View {
        Group {
            if let detail = app.atlas.detail(road) {
                if part == .journey {
                    JourneyPart(road: road, detail: detail, opensSights: opensSights, isBack: $isBack, part: $part)
                } else {
                    VStack(spacing: 0) {
                        bar
                        ScrollView {
                            LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                                RoadSignHeader(road: road, detail: detail, isBack: $isBack, isShort: part != .overview)
                                Section { content(detail).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 40).background(Look.paper) } header: { PartTabs(part: $part) }
                            }
                        }
                        .background(alignment: .top) { Look.green.frame(height: 300) }
                    }
                }
            }
        }
        .page()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            app.keep.change { $0.saw(road.id); $0.explored(road.id) }
            app.hidesTabs = part == .journey
        }
        .onChange(of: part) { app.hidesTabs = part == .journey; if part != .journey { opensSights = false } }
        .onDisappear { app.hidesTabs = false }
    }

    private var bar: some View {
        HStack(spacing: 4) {
            Button { dismiss() } label: { Icon(.back).frame(width: 44, height: 44) }.accessibilityLabel("Back").accessibilityIdentifier("back")
            Spacer()
            RoadActions(road: road)
        }
        .foregroundStyle(.white).padding(.horizontal, 10)
        .background(Look.green.ignoresSafeArea(edges: .top))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private func content(_ d: RoadDetail) -> some View {
        switch part {
        case .overview: OverviewPart(road: road, detail: d, isBack: isBack, part: $part)
        case .geography: GeographyPart(road: road, detail: d)
        case .connections: ConnectionsPart(road: road, detail: d)
        case .history: HistoryPart(road: road, detail: d)
        case .journey, .sights: EmptyView()
        }
    }
}

/// The five parts of a road's page. All of them fit side by side; only very large letters make the row slide.
struct PartTabs: View {
    @Binding var part: RoadPart
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        Group {
            if size > .xLarge {
                ScrollViewReader { reader in
                    ScrollView(.horizontal) { row(24) }
                        .scrollIndicators(.hidden)
                        .onChange(of: part, initial: true) { withAnimation { reader.scrollTo(part, anchor: .center) } }
                }
            } else { row(nil) }
        }
        .background(Look.paper)
        .overlay(alignment: .bottom) { Rule() }
    }

    private func row(_ gap: CGFloat?) -> some View {
        HStack(spacing: gap ?? 0) {
            ForEach(RoadPart.named, id: \.self) { p in
                if gap == nil, p != .overview { Spacer(minLength: 6) }
                Button { part = p } label: {
                    Text(p.title).font(.sign(15.5, p == part ? .heavy : .semibold)).foregroundStyle(p == part ? Look.ink : Look.quiet)
                        .lineLimit(1).minimumScaleFactor(gap == nil ? 0.8 : 1)
                        .frame(minHeight: 48)
                        .overlay(alignment: .bottom) { if p == part { Rectangle().fill(Look.greenText).frame(height: 3) } }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain).id(p)
                .accessibilityAddTraits(p == part ? .isSelected : []).accessibilityIdentifier("part-" + p.rawValue)
            }
        }
        .padding(.horizontal, Look.side)
    }
}

/// The green mileage sign on top of a road's page.
struct RoadSignHeader: View {
    let road: Road
    let detail: RoadDetail
    @Binding var isBack: Bool
    /// Only the name, so that the part below starts higher up.
    var isShort = false

    var body: some View {
        GreenSign {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 16) {
                    let h: CGFloat = road.sign.family == "name" ? 36 : isShort ? 46 : 60
                    SignView(road, height: h).scaleEffect(min(1, 112 / (h * SignArt.shape(road.sign)))).frame(width: min(112, h * SignArt.shape(road.sign)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(road.title).font(.sign(26, .heavy, relativeTo: .title)).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                        Text(under).font(.sign(16, .medium))
                    }
                }
                if !isShort, !stops.isEmpty {
                    Button { withAnimation(.snappy) { isBack.toggle() } } label: {
                        HStack { Text("\(Settings.shared.units == .miles ? "Miles" : "Kilometers") \(road.direction(reversed: isBack).lowercased()) from \(from)").font(.sign(15, .medium, relativeTo: .subheadline)).multilineTextAlignment(.leading); Spacer(); Icon(.swap, size: 19) }
                    }
                    .buttonStyle(QuietPress()).accessibilityHint("Turns around").accessibilityIdentifier("turn")
                    VStack(spacing: 2) {
                        ForEach(stops, id: \.name) { s in
                            HStack(alignment: .firstTextBaseline) { Text(s.name).minimumScaleFactor(0.6).lineLimit(1); Spacer(); Text(Settings.shared.units.number(s.miles)).monospacedDigit() }
                                .font(.sign(22, .bold, relativeTo: .title2)).accessibilityElement(children: .combine)
                        }
                    }
                    .contentTransition(.numericText())
                }
            }
        }
        .padding(.horizontal, 12).padding(.bottom, 12)
        .background(Look.green)
    }

    private var under: String {
        if road.isLoop { return road.route }
        let u = Settings.shared.units
        return road.states.count == 1 ? "\(road.way), \(u.text(road.miles)) in \(road.stateNames)" : "\(road.way), across \(road.states.count) states"
    }
    private var from: String { (isBack ? road.end : road.start)?.full ?? road.stateNames }

    /// Two big places on the way and the end, like a mileage sign beside the road.
    private var stops: [(name: String, miles: Double)] {
        guard !road.isLoop, let end = isBack ? road.start : road.end else { return [] }
        let m = { (t: RoadDetail.Town) in isBack ? road.miles - t.mile : t.mile }
        var towns = detail.towns.filter { m($0) > road.miles * 0.12 && m($0) < road.miles * 0.88 && $0.name != end.name }
        let best = towns.map(\.rank).min() ?? 3
        towns = towns.filter { $0.rank == best }.sorted { $0.people > $1.people }
        var picks: [RoadDetail.Town] = []
        for t in towns where picks.count < 2 && !picks.contains(where: { abs($0.mile - t.mile) < road.miles * 0.15 || $0.name == t.name }) { picks.append(t) }
        return picks.sorted { m($0) < m($1) }.map { ($0.name, m($0)) } + [(end.name, road.miles)]
    }
}

// MARK: Overview

struct OverviewPart: View {
    let road: Road
    let detail: RoadDetail
    let isBack: Bool
    @Binding var part: RoadPart
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let units = Settings.shared.units
        let row = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 22))
        VStack(alignment: .leading, spacing: 0) {
            RoadStrip(road: road, detail: detail).frame(height: 196)
            // Under the map and not on it, where it would cover the end of some roads.
            Button { app.follow = FollowRequest(road: road.id, isReversed: isBack) } label: {
                HStack(spacing: 10) { Image(systemName: "play.fill").font(.system(size: 15)); Text("Ride along in 3D") }
            }
            .buttonStyle(MainButton()).padding(.horizontal, Look.side).padding(.top, 14).accessibilityIdentifier("follow")
            StateRibbon(road: road, detail: detail) { app.open(.state($0)) }.padding(.horizontal, Look.side).padding(.top, 18)
            Text(app.content.stories[road.id]?.lead ?? Describe.lead(road, detail, app.atlas, units))
                .font(.sign(20, .bold, relativeTo: .title3)).lineSpacing(3).padding(.horizontal, Look.side).padding(.top, 20)
            row {
                ForEach(figures(units), id: \.1) { f in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(f.0).font(.sign(28, .heavy, relativeTo: .title)).minimumScaleFactor(0.6).lineLimit(1)
                        Text(f.1).font(.small).foregroundStyle(Look.quiet)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Look.side).padding(.top, 20)
            DrivenRow(road: road).padding(.horizontal, Look.side).padding(.top, 22)
            facts(units).padding(.top, 26)
            VStack(spacing: 10) {
                Button("See every town and exit") { part = .journey }.buttonStyle(SecondButton())
                Button("Show on the map") {
                    app.paths[app.tab] = []
                    app.tab = .atlas
                    NotificationCenter.default.post(name: .showOnAtlas, object: road.id)
                }
                .buttonStyle(SecondButton())
            }
            .padding(.horizontal, Look.side).padding(.top, 24)
        }
    }

    private func figures(_ u: Units) -> [(String, String)] {
        var f: [(String, String)] = []
        if road.states.count > 1 { f.append(("\(road.states.count)", "states")) } else { f.append((u.number(road.miles), u.word(for: road.miles))) }
        if let n = Describe.rank(road, by: .longest, in: app.atlas), [.main, .us, .city].contains(road.kind) { f.append((Words.place(n), "longest \(road.kind.labelInside)")) }
        if let y = road.year { f.append(("\(y)", road.isOpeningYear ? "first opened" : "got its number")) } else { f.append((u.upNumber(road.topFeet), "\(u.upWord) at its highest")) }
        return f
    }

    private func facts(_ u: Units) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading("Quick facts").padding(.bottom, 4)
            Fact("Length", u.text(road.miles))
            if !road.isLoop { Fact(road.isEastWest ? "West end" : "South end", road.start?.full ?? ""); Fact(road.isEastWest ? "East end" : "North end", road.end?.full ?? "") }
            Fact("Kind of road", road.kind.label)
            Fact("Driving time, no stops", Describe.hours(road.miles, road.kind))
            if road.kind.isInterstate || road.kind == .toll || road.tollMiles >= 1 || road.pay != nil { Fact("Tolls", road.tollWords) }
            let names = detail.names.prefix(3).filter { $0.name != road.title }.map(\.name)
            if !names.isEmpty { Fact("Also called", names.joined(separator: ", ")) }
            if road.gaps > 0 { Fact("Gaps", road.gaps == 1 ? "There is a gap where the road stops and starts again" : "There are gaps where the road stops and starts again") }
            Text(road.isOfficialLength ? "The length is the published one. Other distances are measured along the road." : "Length and distances are measured along the road.").font(.small).foregroundStyle(Look.quiet).padding(.top, 10)
        }
        .padding(.horizontal, Look.side)
    }
}

/// A name and a value on one line.
struct Fact: View {
    let name: String, value: String
    init(_ name: String, _ value: String) { self.name = name; self.value = value }
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        VStack(spacing: 0) {
            Group {
                if size.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 2) { Text(name).font(.reading).foregroundStyle(Look.quiet); Text(value).font(.strong) }.frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text(name).font(.reading).foregroundStyle(Look.quiet)
                        Spacer(minLength: 0)
                        Text(value).font(.strong).multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(.vertical, 11)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Lets the person mark a road as driven.
struct DrivenRow: View {
    let road: Road
    @Environment(AppModel.self) private var app
    var body: some View {
        let on = app.keep.all.stamps[road.id]?.driven != nil
        Toggle(isOn: Binding(get: { on }, set: { v in app.keep.change { $0.setDriven(road.id, v) } })) {
            VStack(alignment: .leading, spacing: 1) {
                Text("I’ve driven on this road").font(.strong)
                Text(on ? "It’s in your passport" : "Adds its sign to your passport").font(.small).foregroundStyle(Look.quiet)
            }
        }
        .tint(Look.green).padding(14).background(Look.tint, in: .rect(cornerRadius: Look.corner))
        .sensoryFeedback(.success, trigger: on) { _, new in new }
        .accessibilityIdentifier("driven")
    }
}

/// The whole road on a small map, drawn as a road.
struct RoadStrip: View {
    let road: Road
    let detail: RoadDetail
    @Environment(AppModel.self) private var app

    var body: some View {
        RoadMap(shows: MapShows(look: Settings.shared.mapShows.look, kinds: [], signs: false, towns: false),
                lines: [MapLine(id: road.id, points: app.atlas.line(road).parts.map(\.points), color: UIColor(Color(light: 0x17191A, dark: 0xE9EFEC)), width: 6.5, hasPaint: true)],
                marks: marks, view: MapAim(aim: .box(road.box, most: 11.5)), covered: UIEdgeInsets(top: 34, left: 46, bottom: 34, right: 46), isInteractive: false,
                summary: "Map of \(road.title)")
    }

    private var marks: [MapMark] {
        let line = app.atlas.line(road)
        var m: [MapMark] = road.isLoop ? [] : [MapMark(at: line.point(at: 0), kind: .end, text: road.start?.name ?? ""), MapMark(at: line.point(at: road.miles), kind: .end, text: road.end?.name ?? "")]
        for t in detail.towns.filter({ $0.rank == 1 }).sorted(by: { $0.people > $1.people }).prefix(7) where t.name != road.start?.name && t.name != road.end?.name { m.append(MapMark(at: line.point(at: t.mile), kind: .stop, text: t.name)) }
        return m
    }
}

/// The road cut into its states, each as long as its share.
struct StateRibbon: View {
    let road: Road
    let detail: RoadDetail
    var picked: String?
    var tap: ((String) -> Void)?

    var body: some View {
        GeometryReader { box in
            let gap = 3.0, n = Double(detail.states.count), w = box.size.width - gap * (n - 1)
            HStack(alignment: .top, spacing: gap) {
                ForEach(detail.states) { s in
                    let width = max(2, w * s.miles / road.miles)
                    VStack(spacing: 6) {
                        Canvas { c, size in
                            c.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 2.5), with: .color(picked == nil || picked == s.code ? Look.asphalt : Look.bar))
                            guard size.width > 14 else { return }
                            c.stroke(Path { $0.move(to: CGPoint(x: 5, y: size.height / 2)); $0.addLine(to: CGPoint(x: size.width - 5, y: size.height / 2)) }, with: .color(.white), style: StrokeStyle(lineWidth: 2.2, dash: [8, 7]))
                        }
                        .frame(height: 19)
                        Text(width > 18 ? s.code : " ").font(.fixedSign(12.5, .bold)).foregroundStyle(Look.quiet).fixedSize()
                    }
                    .frame(width: width)
                    .contentShape(.rect)
                    .onTapGesture { tap?(s.code) }
                }
            }
        }
        .frame(height: 42)
        .accessibilityElement()
        .accessibilityLabel(detail.states.map { "\($0.name), \(Settings.shared.units.text($0.miles))" }.joined(separator: ". "))
    }
}

extension Road {
    /// Where people pay on this road, in a few words.
    @MainActor var tollWords: String {
        if tollMiles > miles * 0.97 { return "The whole way" }
        if tollMiles > miles * 0.85 { return "Most of the way" }
        if tollMiles >= 1 { return "On about \(Settings.shared.units.text(tollMiles.rounded())) of it" }
        return switch pay {
        case "bridge": "At a bridge or a tunnel"
        case "lanes": "Only in the fast lanes"
        case "part": "On a part of it"
        default: "Nowhere that we know of"
        }
    }
}
