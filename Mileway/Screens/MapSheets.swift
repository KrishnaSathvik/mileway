import MilewayKit
import SwiftUI

/// The top of a sheet: a title and a way out.
struct SheetTop: View {
    let title: String
    @Environment(\.dismiss) private var dismiss
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack(alignment: .top) {
            Text(title).font(.sign(25, .heavy, relativeTo: .title)).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: { Icon(.close, size: 20).frame(width: 44, height: 44) }.foregroundStyle(Look.ink).accessibilityLabel("Close").accessibilityIdentifier("close")
        }
        .padding(.leading, Look.side).padding(.trailing, 10).padding(.top, 16)
    }
}

/// Which roads the map shows, and how the land looks.
struct LayersSheet: View {
    var body: some View {
        @Bindable var settings = Settings.shared
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetTop("Map view")
                Choice(options: MapLook.allCases.map { ($0, $0.label) }, value: $settings.mapShows.look, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.horizontal, Look.side).padding(.vertical, 12)
                row("Interstates", "The main roads between cities", RoadSign(family: "i", text: "70"), [.main])
                row("City Interstates", "Three numbers, mostly around cities", RoadSign(family: "i", text: "270"), [.city])
                row("US highways", "The older national roads", RoadSign(family: "us", text: "50"), [.us])
                row("State highways", "The larger ones. They appear as you zoom in", RoadSign(family: "CO", text: "470"), [.state])
                row("Named toll roads", "Such as the Kansas Turnpike", RoadSign(family: "name", text: "KTA"), [.toll])
                row("Scenic and historic roads", "Such as Route 66", RoadSign(family: "hist", text: "66"), [.scenic, .historic])
                Toggle(isOn: $settings.mapShows.tolls) {
                    HStack(spacing: 14) {
                        Capsule().fill(Look.greenText).frame(width: 40, height: 6).frame(width: 50)
                        words("Tolls", "Shows in green where you pay")
                    }
                }
                .tint(Look.green).padding(.horizontal, Look.side).padding(.vertical, 10)
            }
            .padding(.bottom, 24)
        }
        .page()
        .presentationDragIndicator(.visible)
    }

    private func words(_ title: String, _ under: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(title).font(.strong); Text(under).font(.small).foregroundStyle(Look.quiet) }
    }

    private func row(_ title: String, _ under: String, _ sign: RoadSign, _ kinds: Set<RoadKind>) -> some View {
        let settings = Settings.shared
        return VStack(spacing: 0) {
            Toggle(isOn: Binding(get: { !settings.mapShows.kinds.isDisjoint(with: kinds) }, set: { on in if on { settings.mapShows.kinds.formUnion(kinds) } else { settings.mapShows.kinds.subtract(kinds) } })) {
                HStack(spacing: 14) { SignView(sign, height: 30).frame(width: 50); words(title, under) }
            }
            .tint(Look.green).padding(.horizontal, Look.side).padding(.vertical, 10)
            Rule().padding(.leading, 84)
        }
    }
}

/// Which highway the person is on, and what lies ahead. For passengers, or when parked.
struct HereSheet: View {
    let show: (Road, Coordinate) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var near: [(road: Road, mile: Double, away: Double)] = []
    @State private var reversed: Bool?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetTop("What road am I on?")
                switch app.here.status {
                case .notAsked: ask
                case .off: off
                case .looking: HStack(spacing: 12) { ProgressView(); Text("Finding where you are").font(.reading) }.padding(Look.side)
                case .lost: words("Your iPhone can’t tell where you are right now.", "This can happen indoors or in a tunnel. Try again in a moment.") { Button("Try again") { app.here.look() }.buttonStyle(MainButton()) }
                case .found: if let first = near.first, first.away < 0.12 { on(first) } else { off(road: near) }
                }
            }
            .padding(.bottom, 30)
        }
        .page()
        .presentationDragIndicator(.visible)
        .presentationDetents(app.here.status == .found ? [.large] : [.medium, .large])
        .task { if app.here.status != .notAsked || Launch.at != nil { app.here.look() } }
        .onChange(of: app.here.at, initial: true) { find() }
        .onDisappear { app.here.rest() }
    }

    private func find() {
        guard let c = app.here.at else { return }
        near = app.atlas.roads(near: c, within: 30).sorted { a, b in
            // On a stretch that several roads share, the bigger road comes first.
            abs(a.away - b.away) < 0.08 ? order(a.road) < order(b.road) : a.away < b.away
        }
        if let first = near.first, let way = app.here.course, reversed == nil {
            let h = app.atlas.line(first.road).heading(at: first.mile, over: 2)
            reversed = abs((way - h + 540).truncatingRemainder(dividingBy: 360) - 180) > 90
        }
    }
    private func order(_ r: Road) -> Double { ([.main: 0, .city: 1, .toll: 2, .us: 3, .scenic: 4, .state: 5, .historic: 6][r.kind] ?? 7) - min(r.miles, 3000) / 3001 }

    private func words<Buttons: View>(_ title: String, _ text: String, @ViewBuilder _ buttons: () -> Buttons) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.lead)
            Text(text).font(.reading).foregroundStyle(Look.quiet)
            buttons().padding(.top, 6)
        }
        .padding(Look.side)
    }

    private var ask: some View {
        words("See which highway you’re on, where it goes and what comes next.", "Your iPhone will ask if Mileway may use your location. Mileway doesn’t keep it or pass it on, and only uses it while this page is open. Leave this to a passenger, or stop first.") {
            Button("Find my road") { app.here.look() }.buttonStyle(MainButton()).accessibilityIdentifier("find-my-road")
        }
    }

    private var off: some View {
        words("Mileway can’t see your location.", "To use this page, turn on Location for Mileway in the iPhone’s Settings. Everything else in the app works without it.") {
            Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }.buttonStyle(MainButton())
        }
    }

    // MARK: On a road

    @ViewBuilder private func on(_ n: (road: Road, mile: Double, away: Double)) -> some View {
        let r = n.road, units = Settings.shared.units, detail = app.atlas.detail(r), back = reversed ?? false
        let togo = back ? n.mile : r.miles - n.mile
        VStack(alignment: .leading, spacing: 18) {
            GreenSign {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        SignView(r, height: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.title).font(.sign(25, .heavy, relativeTo: .title))
                            Button { reversed = !back } label: { HStack(spacing: 6) { Text(r.direction(reversed: back)).font(.sign(16, .semibold)); Icon(.swap, size: 17) } }
                                .accessibilityHint("Turns around")
                        }
                    }
                    ForEach(ahead(detail, n.mile, back), id: \.id) { t in
                        HStack(alignment: .firstTextBaseline) { Text(t.name); Spacer(); Text(units.number(abs(t.mile - n.mile))) }.font(.sign(23, .bold, relativeTo: .title2))
                    }
                }
            }
            VStack(spacing: 0) {
                if let state = detail?.state(at: n.mile) {
                    fact("Where you are", app.here.at.flatMap { app.atlas.town(near: $0) }.map { "Near \($0.name), \(state.name)" } ?? state.name)
                    if let line = border(detail, state, back) { fact("Next state", "\(line.name) in \(units.text(line.away(n.mile)))") }
                }
                if !r.isLoop {
                    fact("\(units == .miles ? "Miles" : "Kilometers") from the \(r.isEastWest ? "west" : "south") end", "\(units.number(n.mile)) of \(units.number(r.miles))")
                    fact("\(units == .miles ? "Miles" : "Kilometers") left", "\(units.number(togo)) to \((back ? r.start : r.end)?.name ?? "the end")")
                }
                if let m = next(detail, n.mile, back, r) { fact("Next highway", "\(m.road.short) in \(units.text(m.away))") }
            }
            HStack(spacing: 10) {
                Button("Show on the map") { if let c = app.here.at { show(r, c) } }.buttonStyle(MainButton())
                Button("See details") { app.isSearching = false; show(r, app.here.at ?? r.middle); app.open(.road(r.id)) }.buttonStyle(SecondButton())
            }
            let others = near.dropFirst().filter { $0.away < 0.12 }
            if !others.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Also on this stretch of road").font(.small).foregroundStyle(Look.quiet)
                    HStack(spacing: 8) { ForEach(others.prefix(5), id: \.road.id) { SignView($0.road, height: 34) } }
                }
            }
            Text("Based on your location, so it can be off by a little. Leave this to a passenger, or stop first.").font(.small).foregroundStyle(Look.quiet)
        }
        .padding(Look.side)
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) { Text(name).font(.reading).foregroundStyle(Look.quiet); Spacer(); Text(value).font(.strong).multilineTextAlignment(.trailing) }.padding(.vertical, 11)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }

    private func ahead(_ d: RoadDetail?, _ mile: Double, _ back: Bool) -> [RoadDetail.Town] {
        guard let d else { return [] }
        let list = back ? d.towns.reversed().filter { $0.mile < mile - 1 } : d.towns.filter { $0.mile > mile + 1 }
        var result: [RoadDetail.Town] = []
        for rank in [1, 2, 3] {
            for t in list where t.rank == rank && result.count < 3 && !result.contains(t) { result.append(t) }
        }
        return result.sorted { abs($0.mile - mile) < abs($1.mile - mile) }
    }
    private func border(_ d: RoadDetail?, _ now: RoadDetail.StatePart, _ back: Bool) -> (name: String, away: (Double) -> Double)? {
        guard let d, let i = d.states.firstIndex(of: now) else { return nil }
        let j = back ? i - 1 : i + 1
        guard d.states.indices.contains(j) else { return nil }
        return (d.states[j].name, { abs((back ? now.from : now.to) - $0) })
    }
    private func next(_ d: RoadDetail?, _ mile: Double, _ back: Bool, _ r: Road) -> (road: Road, away: Double)? {
        let all = (d?.meetings ?? []).filter { back ? $0.mile < mile - 0.5 : $0.mile > mile + 0.5 }.compactMap { m in app.road(m.road).map { (road: $0, away: abs(m.mile - mile)) } }
        // An Interstate is the one to know about, unless it is hours away.
        return all.filter { $0.road.kind.isInterstate && $0.away < 60 }.min { $0.away < $1.away } ?? all.min { $0.away < $1.away }
    }

    // MARK: Not on a road

    @ViewBuilder private func off(road near: [(road: Road, mile: Double, away: Double)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("You’re not on a highway right now.").font(.lead)
            Text(near.isEmpty ? "There is no highway in Mileway within \(Settings.shared.units.text(30)) of you." : "These are the closest ones.").font(.reading).foregroundStyle(Look.quiet)
        }
        .padding(Look.side)
        ForEach(near.prefix(6), id: \.road.id) { n in
            Button { show(n.road, app.atlas.line(n.road).point(at: n.mile)) } label: { RoadRow(road: n.road, figure: Settings.shared.units.text(n.away)) }.buttonStyle(QuietPress())
            Rule().padding(.leading, 84)
        }
    }
}
