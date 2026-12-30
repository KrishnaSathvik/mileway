import MilewayKit
import SwiftUI

/// The first screen: the whole country and its highways.
struct AtlasScreen: View {
    enum Way: Hashable { case across, up }
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picked = ""
    @State private var aim = MapAim.country
    @State private var isSmall = false
    /// The map shows a place without a highway, so there is no road to name.
    @State private var isBare = false
    @State private var sheet: Sheet?
    @State private var bottom: CGFloat = 330
    /// Room for the clock above the map, and the height of the screen below it.
    @State private var above: CGFloat = 59
    @State private var height: CGFloat = 704
    private enum Sheet: String, Identifiable { case layers, here, settings, thanks; var id: String { rawValue } }

    private var road: Road { app.road(picked) ?? app.todaysRoad }
    private var settings: Settings { .shared }
    /// What lies over the map, so that the country is drawn in the free part.
    private var covered: UIEdgeInsets {
        let more: CGFloat = showsHint && height > 640 ? 58 : 0
        return UIEdgeInsets(top: above + 69, left: 14, bottom: bottom + 62 + more, right: 14)
    }
    private var showsHint: Bool { !settings.knowsBand && !isSmall }

    var body: some View {
        ZStack(alignment: .bottom) {
            RoadMap(shows: settings.mapShows, picked: road.id, marks: ends, view: aim,
                    covered: covered, showsPerson: app.here.status == .found && Launch.at == nil,
                    summary: "Map of the United States with \(road.title) in green",
                    tapped: { tapped($0) }, moved: { if !isSmall { isBare = false; withAnimation(.snappy) { isSmall = true } } },
                    rested: { if isSmall { fit(to: $0, zoom: $1) } })
                .ignoresSafeArea(edges: .top)
            // The letters grow, but not so far that the map is gone. The road's own page has no such limit.
            VStack(spacing: 10) {
                top
                if let away { note(away) }
                credit
                Spacer()
                tools
                if showsHint { hint.transition(.opacity) }
                panel
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        // On a small iPhone the country would shrink to a stamp above the hint. There the buttons may lie on its south for a while.
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { above = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .page()
        .onAppear { if picked.isEmpty { picked = app.todaysRoad.id } }
        .sheet(item: $sheet) { which in
            switch which {
            case .layers: LayersSheet().presentationDetents([.medium, .large])
            case .here: HereSheet { road, spot in
                sheet = nil
                pick(road, moves: false)
                aim = MapAim(aim: .spot(spot, zoom: 9.5), turn: aim.turn + 1)
                isSmall = true
            }
            case .settings: SettingsScreen()
            case .thanks: ThanksPage()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .showOnAtlas)) { note in
            guard let id = note.object as? String, let r = app.road(id) else { return }
            isSmall = false
            pick(r, moves: true)
        }
        .task {
            #if DEBUG
            if let id = Launch.part, Launch.open == "atlas", let r = app.road(id) { pick(r, moves: true) }
            if Launch.open == "layers" { sheet = .layers }
            if Launch.open == "here" { sheet = .here }
            if Launch.open == "settings" { sheet = .settings }
            if Launch.open == "thanks" { sheet = .thanks }
            if Launch.open == "map", let t = Launch.at?.split(separator: ",").compactMap({ Double($0) }), t.count == 3 {
                isSmall = true
                aim = MapAim(aim: .spot(Coordinate(lon: t[0], lat: t[1]), zoom: t[2]), turn: 1)
            }
            #endif
        }
    }

    private var ends: [MapMark] {
        guard !road.isLoop else { return [] }
        let line = app.atlas.line(road)
        return [MapMark(at: line.point(at: 0), kind: .end, text: road.start?.name ?? ""), MapMark(at: line.point(at: road.miles), kind: .end, text: road.end?.name ?? "")]
    }

    /// What is missing without a connection. The highways themselves are all on the phone.
    private var away: String? {
        guard !app.isOnline else { return nil }
        if settings.mapShows.look == .satellite { return "No connection, so the satellite pictures may be missing. The highways all work." }
        return isSmall ? "No connection. The highways all work. The small streets come back when you’re online." : nil
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.small).foregroundStyle(Look.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats()
            .padding(.horizontal, 16)
    }

    // MARK: Parts

    private var top: some View {
        HStack(spacing: 10) {
            Button { app.isSearching = true } label: {
                HStack(spacing: 10) {
                    Icon(.search, size: 20)
                    Text("Search 70, Route 66 or Denver").font(.sign(16, .medium)).foregroundStyle(Look.quiet).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Look.ink)
                .padding(.horizontal, 14).frame(height: 50)
                .background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats()
            }
            .buttonStyle(QuietPress())
            .accessibilityLabel("Search").accessibilityIdentifier("search")
            Button { sheet = .settings } label: { NamedIcon(.settings, "Settings").frame(width: 58, height: 50).foregroundStyle(Look.ink).background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats() }
                .buttonStyle(QuietPress()).accessibilityLabel("Settings").accessibilityIdentifier("settings")
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    /// The people who drew the roads ask to be named on the map itself.
    private var credit: some View {
        Button { sheet = .thanks } label: {
            Text("© OpenStreetMap, OpenMapTiles").font(.fixedSign(11)).foregroundStyle(Look.ink)
                .padding(.horizontal, 7).padding(.vertical, 3).background(Look.paper.opacity(0.75), in: .capsule)
        }
        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 16).padding(.top, -4)
        .accessibilityLabel("Where the map comes from").accessibilityIdentifier("credit")
    }

    private var tools: some View {
        HStack(spacing: 8) {
            Button { sheet = .here } label: { tool(.locate, "What road am I on?") }.accessibilityIdentifier("here")
            Spacer(minLength: 0)
            Button { sheet = .layers } label: { tool(.layers, "Map view") }.accessibilityHint("Choose what the map shows").accessibilityIdentifier("layers")
        }
        .buttonStyle(QuietPress())
        .padding(.horizontal, 16)
    }
    private func tool(_ glyph: Glyph, _ name: String) -> some View {
        HStack(spacing: 8) {
            Icon(glyph, size: 20)
            Text(name).font(.sign(15.5, .bold, relativeTo: .subheadline)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Look.ink).padding(.horizontal, 13).frame(minHeight: 46)
        .background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats()
    }

    private var panel: some View {
        VStack(spacing: 0) {
            if isSmall { if !isBare { small.transition(.opacity) } } else {
                RoadBand(roads: neighbors, picked: Binding(get: { road.id }, set: { id in if let r = app.road(id) { pick(r, moves: r.miles < 300 || aim != .country) } }), used: learned)
                    .padding(.bottom, -2)
                details.background(Look.paper)
            }
        }
        // A map the person has moved must not jump when the card comes, goes, or names a road with a longer name.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if $0 > 1 { bottom = isSmall ? min(bottom, $0) : $0 } }
    }

    /// Said once, right above the road it is about. It goes away for good when the road is used, or the hint is closed.
    private var hint: some View {
        HStack(spacing: 4) {
            Text("Swipe the road to pick another highway").font(.sign(15.5, .bold, relativeTo: .subheadline)).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10)
                .accessibilityLabel("Hint: to pick another highway, find Choose a highway and swipe up or down.").accessibilityIdentifier("band-hint")
            Button { learned() } label: { Icon(.close, size: 18).frame(width: 44, height: 44) }.accessibilityLabel("Close this hint").accessibilityIdentifier("close-hint")
        }
        .foregroundStyle(.white).padding(.leading, 16).padding(.trailing, 2)
        .background(Look.asphalt, in: .rect(cornerRadius: Look.corner))
        .overlay(alignment: .bottom) {
            Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 18, y: 0)); $0.addLine(to: CGPoint(x: 9, y: 8)); $0.closeSubpath() }.fill(Look.asphalt).frame(width: 18, height: 8).offset(y: 8).accessibilityHidden(true)
        }
        .floats()
        .padding(.horizontal, 16).padding(.bottom, 2)
    }
    private func learned() {
        guard !settings.knowsBand else { return }
        withAnimation(reduceMotion ? nil : .snappy) { settings.knowsBand = true }
    }

    private var small: some View {
        Button { withAnimation(.snappy) { isSmall = false } } label: {
            HStack(spacing: 12) {
                SignView(road, height: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(road.title).font(.strong).foregroundStyle(Look.ink)
                    Text(road.whereabouts).font(.small).foregroundStyle(Look.quiet).lineLimit(1)
                }
                Spacer(minLength: 0)
                Icon(.down, size: 20).rotationEffect(.degrees(180)).foregroundStyle(Look.quiet)
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .background(Look.raised, in: .rect(cornerRadius: 14)).floats()
        }
        .buttonStyle(QuietPress())
        .padding(.horizontal, 16).padding(.bottom, 12)
        .accessibilityHint("Shows more about this road").accessibilityIdentifier("open-panel")
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(sort).foregroundStyle(Look.quiet)
                Spacer(minLength: 0)
                if road.kind == .main || road.kind == .us {
                    // The band holds one direction at a time. This brings the other half of the numbers.
                    Button { turn(road.isEastWest ? .up : .across) } label: {
                        HStack(spacing: 5) { Text(road.isEastWest ? "Show north to south roads" : "Show east to west roads"); Icon(.swap, size: 16) }.frame(minHeight: 32).contentShape(.rect)
                    }
                    .buttonStyle(QuietPress()).foregroundStyle(Look.greenText).accessibilityIdentifier("turn-band")
                }
            }
            .font(.sign(14.5, .bold, relativeTo: .subheadline)).lineLimit(1).minimumScaleFactor(0.75).frame(minHeight: 32)
            HStack(spacing: 6) {
                // A number stays on one line. Only a long name takes two.
                Text(road.title).font(.pageTitle).lineLimit(road.digits == nil ? 2 : 1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                RoadActions(road: road).padding(.trailing, -4)
            }
            Text(road.route).font(.sign(16.5, .regular)).padding(.top, 2)
            Text(facts).font(.sign(16.5, .bold)).padding(.top, 2)
            HStack(spacing: 10) {
                Button("Ride along in 3D") { app.follow = FollowRequest(road: road.id) }.buttonStyle(MainButton()).accessibilityIdentifier("follow")
                Button("See details") { app.open(.road(road.id)) }.buttonStyle(SecondButton()).accessibilityIdentifier("details")
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, Look.side).padding(.bottom, 14)
        .fixedSize(horizontal: false, vertical: true)
        .animation(nil, value: road)
    }

    /// Why this road is here, or what sort of road it is.
    private var sort: String {
        guard road == app.todaysRoad else { return road.kind.label }
        return app.isFirstDay ? "Try this one first" : "Today’s road"
    }

    private var facts: String {
        let miles = settings.units.text(road.miles)
        if road.isLoop { return miles + " all the way around" }
        return road.states.count > 1 ? "\(miles) through \(road.states.count) states" : "\(miles), all in \(road.stateNames)"
    }

    // MARK: Choosing

    /// The signs next to each other on the band: roads of the same sort, in order of their number.
    private var neighbors: [Road] {
        let r = road
        switch r.kind {
        case .main: return app.atlas.roads.filter { $0.kind == .main && $0.isEastWest == r.isEastWest }
        case .us: return app.atlas.roads.filter { $0.kind == .us && $0.isEastWest == r.isEastWest }
        case .city:
            let family = app.atlas.roads.filter { $0.kind == .city && $0.parent == r.parent }
            return family.count > 1 ? family : app.atlas.roads.filter { $0.kind == .city && $0.states.contains(r.states[0]) }
        case .state: return app.atlas.roads.filter { $0.kind == .state && $0.states[0] == r.states[0] }
        default: return app.atlas.roads.filter { $0.kind == r.kind }
        }
    }

    private func turn(_ way: Way) {
        let all = app.atlas.roads.filter { $0.kind == road.kind && $0.isEastWest == (way == .across) }
        guard road.isEastWest != (way == .across), let next = all.first(where: { $0.id == (road.kind == .main ? (way == .across ? "I-70" : "I-35") : (way == .across ? "US-50" : "US-61")) }) ?? all.first else { return }
        pick(next, moves: true)
    }

    private func pick(_ r: Road, moves: Bool) {
        picked = r.id
        guard moves else { return }
        aim = r.miles > 300 && !r.states.contains("AK") && !r.states.contains("HI") ? MapAim(aim: MapAim.country.aim, turn: aim.turn + 1) : MapAim(aim: .box(r.box, most: 11), turn: aim.turn + 1)
    }

    /// The card names a road that can be seen: the picked one while it is there, or else the main road of the place the map went to.
    private func fit(to box: [Double], zoom: Double) {
        let isThere = app.atlas.line(road).passes(through: box)
        // The smaller roads are only drawn from closer up.
        let drawn = settings.mapShows.kinds.filter { $0 == .main || zoom >= ($0 == .state ? 6.2 : $0 == .city || $0 == .toll ? 5 : 4.6) }
        let next = isThere ? road : app.atlas.mainRoad(in: box, kinds: drawn)
        withAnimation(.snappy) {
            if let next, next.id != picked { picked = next.id }
            isBare = next == nil
        }
    }

    private func tapped(_ r: Road?) {
        guard let r else { return }
        picked = r.id
        withAnimation(.snappy) { isSmall = false }
    }
}

extension Notification.Name { static let showOnAtlas = Notification.Name("showOnAtlas") }

/// What a person can do with a road, wherever its name stands.
struct RoadActions: View {
    let road: Road
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 2) {
            Button { app.compare(with: road) } label: { NamedIcon(.compare, "Compare") }.accessibilityLabel("Compare").accessibilityIdentifier("compare")
            SaveButton(road: road)
            ShareRoad(road: road)
        }
        .foregroundStyle(Look.ink)
    }
}

/// Saves a road, or lets it go again.
struct SaveButton: View {
    let road: Road
    @Environment(AppModel.self) private var app
    var body: some View {
        let on = app.keep.has(road)
        Button { app.keep.toggle(road) } label: { NamedIcon(.saved, on ? "Saved" : "Save", isFilled: on) }
            .sensoryFeedback(.success, trigger: on) { _, new in new }
            .accessibilityLabel(on ? "Saved. Tap to remove" : "Save").accessibilityIdentifier("save")
    }
}

/// Share the road as words, or as a poster.
struct ShareRoad: View {
    let road: Road
    @Environment(AppModel.self) private var app
    var body: some View {
        Menu {
            Button("Make a poster", systemImage: "photo") { app.poster = road }
            ShareLink(item: "\(road.title): \(road.route). \(Settings.shared.units.text(road.miles)) through \(road.stateNames).") { Label("Share as text", systemImage: "text.alignleft") }
        } label: { NamedIcon(.share, "Share") }
            .accessibilityLabel("Share").accessibilityIdentifier("share")
    }
}
