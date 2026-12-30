import MapLibre
import MilewayKit
import SwiftUI

/// One stop on the way down the road.
struct JourneyStop: Hashable, Identifiable {
    enum Kind: Hashable { case town(Int), exit, sight(RoadDetail.SightKind) }
    let kind: Kind
    let name: String
    /// A second line for the list and the card.
    let more: String
    let mile: Double
    /// Lower comes first when there is no room for everything.
    let weight: Double
    var id: String { "\(name)|\(mile)|\(more)" }
}

/// The whole road from end to end. The map turns so that the road always runs down the screen.
struct JourneyPart: View {
    enum Detail: Hashable { case cities, towns, exits, sights }
    let road: Road
    let detail: RoadDetail
    var opensSights = false
    @Binding var isBack: Bool
    @Binding var part: RoadPart
    @State private var show = Detail.cities
    @State private var isList = false
    @State private var picked: JourneyStop?
    @State private var mile = 0.0
    @State private var jump = 0
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var speaks

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { dismiss() } label: { Icon(.back).frame(width: 40, height: 44) }.accessibilityLabel("Back").accessibilityIdentifier("back")
                SignView(road, height: road.sign.family == "name" ? 24 : 34)
                Text(road.title).font(.sign(18, .heavy)).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Button { picked = nil; isBack.toggle() } label: {
                    HStack(spacing: 6) { Text(road.direction(reversed: isBack)).font(.sign(15, .bold, relativeTo: .subheadline)).lineLimit(1).minimumScaleFactor(0.7); Icon(.swap, size: 18) }.foregroundStyle(Look.greenText).frame(minHeight: 44)
                }
                .accessibilityHint("Turns around").accessibilityIdentifier("turn")
            }
            .foregroundStyle(Look.ink).padding(.leading, 8).padding(.trailing, 16)
            PartTabs(part: $part)
            if isList || typeSize.isAccessibilitySize || speaks { list } else { map }
        }
        .onAppear {
            if road.miles < 60 { show = .exits; if stops(.exits).isEmpty { show = .towns } }
            if opensSights { show = .sights; isList = true }
            switch Launch.at { case "towns": show = .towns; case "exits": show = .exits; case "sights": show = .sights; case "list": isList = true; show = .towns; default: break }
            if Launch.open == "road", Launch.at == "towns" { mile = 330; jump += 1; picked = stops(.towns).min { abs($0.mile - 348) < abs($1.mile - 348) } }
            if Launch.open == "road", Launch.at == "exits" { mile = 505; jump += 1 }
            if Launch.open == "road", Launch.at == "sights" { mile = 400; jump += 1 }
        }
    }

    private var map: some View {
        ZStack(alignment: .bottom) {
            JourneyMap(road: road, detail: detail, line: app.atlas.line(road), stops: stops(show), perMile: perMile, isBack: isBack, picked: picked, mile: $mile, jump: jump) { picked = $0 }
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .topLeading) {
                    Text("\(Settings.shared.units == .miles ? "Miles" : "Kilometers") from\n\((isBack ? road.end : road.start)?.name ?? "the start")")
                        .font(.fixedSign(12, .bold)).padding(.horizontal, 9).padding(.vertical, 6).background(Look.raised, in: .rect(cornerRadius: 8)).floats().padding(12).accessibilityHidden(true)
                }
            VStack(spacing: 10) {
                HStack {
                    if let picked { card(picked).transition(.move(edge: .bottom).combined(with: .opacity)) } else { Spacer() }
                    if picked == nil { Button { isList = true } label: { mode(.list, "List").background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats() }.buttonStyle(QuietPress()).accessibilityLabel("Show as a list").accessibilityIdentifier("as-list") }
                }
                choice.floats()
            }
            .padding(.horizontal, 12).padding(.bottom, 10)
            .animation(.snappy, value: picked)
        }
    }

    private var choice: some View {
        Choice(options: [(Detail.cities, "Big cities"), (.towns, "Towns"), (.exits, "Exits"), (.sights, "Sights")], value: Binding(get: { show }, set: { show = $0; picked = nil }), isFull: true)
    }

    private func mode(_ glyph: Glyph, _ name: String) -> some View {
        HStack(spacing: 7) { Icon(glyph, size: 20); Text(name).font(.sign(15.5, .bold, relativeTo: .subheadline)) }.foregroundStyle(Look.ink).padding(.horizontal, 13).frame(minHeight: 46)
    }

    private func card(_ s: JourneyStop) -> some View {
        let u = Settings.shared.units, go = { (m: Double) in isBack ? road.miles - m : m }
        let all = stops(show).sorted { go($0.mile) < go($1.mile) }, before = all.firstIndex(of: s).flatMap { $0 > 0 ? all[$0 - 1] : nil }
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(s.name).font(.lead)
                if !s.more.isEmpty { Text(s.more).font(.small).foregroundStyle(Look.quiet) }
                Text("\(u.text(go(s.mile))) from \((isBack ? road.end : road.start)?.name ?? "the start")").font(.small)
                if let before { Text("\(u.text(abs(go(s.mile) - go(before.mile)))) after \(before.name)").font(.small) }
                if !road.isLoop { Text("\(u.text(road.miles - go(s.mile))) left to \((isBack ? road.start : road.end)?.name ?? "the end")").font(.small) }
            }
            Spacer(minLength: 0)
            if case .sight = s.kind { KeepButton(item: .init(kind: .sight, ref: s.name, road: road.id, mile: s.mile), name: s.name).foregroundStyle(Look.greenText) }
            Button { picked = nil } label: { Icon(.close, size: 16).frame(width: 36, height: 36) }.foregroundStyle(Look.quiet).accessibilityLabel("Close")
        }
        .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 12).background(Look.raised, in: .rect(cornerRadius: 14)).floats()
    }

    /// Everything, with nothing left out for lack of room.
    private var list: some View {
        let u = Settings.shared.units, go = { (m: Double) in isBack ? road.miles - m : m }
        let parts = isBack ? detail.states.reversed() : detail.states, all = stops(show).sorted { go($0.mile) < go($1.mile) }
        return VStack(spacing: 0) {
            choice.background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(12)
            ScrollView {
                if show == .sights { SightsPart(road: road, detail: detail, isBack: isBack, showsAll: opensSights).padding(.bottom, 80) } else {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(parts) { s in
                        Section {
                            let inside = all.filter { $0.mile >= s.from && ($0.mile < s.to || s == detail.states.last) }
                            if inside.isEmpty { Text("None here").font(.small).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.vertical, 14) }
                            ForEach(inside) { stop in
                                HStack(spacing: 14) {
                                    Text(u.number(go(stop.mile).rounded())).font(.fixedSign(15, .bold)).monospacedDigit().foregroundStyle(.white).frame(minWidth: 52, minHeight: 28).background(Look.green, in: .rect(cornerRadius: 5))
                                    VStack(alignment: .leading, spacing: 1) { Text(stop.name).font(.strong); if !stop.more.isEmpty { Text(stop.more).font(.small).foregroundStyle(Look.quiet) } }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, Look.side).padding(.vertical, 9).accessibilityElement(children: .combine)
                                Rule().padding(.leading, 86)
                            }
                        } header: {
                            HStack { Text(s.name).font(.strong); Spacer(); Text(u.text(s.miles)).font(.small) }.foregroundStyle(.white).padding(.horizontal, Look.side).padding(.vertical, 9).background(Look.asphalt)
                        }
                    }
                }
                .padding(.bottom, 80)
                }
            }
            .overlay(alignment: .bottom) {
                if !typeSize.isAccessibilitySize && !speaks {
                    Button { isList = false } label: { mode(.atlas, "Map").background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats() }
                        .buttonStyle(QuietPress()).padding(.bottom, 14).accessibilityLabel("Show on the map").accessibilityIdentifier("as-map")
                }
            }
        }
    }

    // MARK: Stops

    private var perMile: Double {
        switch show {
        case .cities: 0.95
        case .towns: 4.6
        case .exits: 20
        case .sights: 4.6
        }
    }

    private func stops(_ d: Detail) -> [JourneyStop] {
        switch d {
        case .cities:
            let best = detail.towns.contains { $0.rank == 1 } ? 1 : detail.towns.contains { $0.rank == 2 } ? 2 : 3
            return detail.towns.filter { $0.rank <= best }.map(town)
        case .towns: return detail.towns.map(town)
        case .exits:
            return detail.exits.map { e in
                let to = e.toward.isEmpty ? e.roads : e.toward
                return JourneyStop(kind: .exit, name: "Exit \(e.number)", more: Words.list(Array(to.prefix(3))), mile: e.mile, weight: e.roads.isEmpty ? 2 : 1)
            }
        case .sights:
            return detail.sights.map { s in
                let u = Settings.shared.units
                return JourneyStop(kind: .sight(s.kind), name: s.name, more: s.isOnTheRoad ? s.label : "\(s.label), \(u.text(s.away.rounded())) away", mile: s.mile, weight: [.np: 0, .tunnel: 1, .pass: 1, .nat: 2, .bridge: 3, .sp: 4, .river: 5][s.kind]! - min(s.size, 1000) / 1001)
            }
        }
    }
    private func town(_ t: RoadDetail.Town) -> JourneyStop {
        JourneyStop(kind: .town(t.rank), name: t.name, more: t.people > 0 ? "\(States.name(t.state)), \(Words.people(t.people)) people" : States.name(t.state), mile: t.mile, weight: Double(t.rank) - min(Double(t.people), 9e6) / 1e7)
    }
}

// MARK: The turning map

struct JourneyMap: UIViewRepresentable {
    let road: Road, detail: RoadDetail, line: RoadLine
    let stops: [JourneyStop]
    let perMile: Double
    let isBack: Bool
    let picked: JourneyStop?
    @Binding var mile: Double
    let jump: Int
    let tapped: (JourneyStop?) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(AppModel.self) private var app

    func makeUIView(context: Context) -> JourneyMapView { JourneyMapView() }
    func updateUIView(_ view: JourneyMapView, context: Context) { view.show(self, isDark: scheme == .dark, online: app.isOnline) }
}

final class JourneyMapView: UIView, UIScrollViewDelegate, MLNMapViewDelegate {
    private let map = MLNMapView(frame: CGRect(x: 0, y: 0, width: 393, height: 700), styleURL: MapStyle.empty)
    private let art = JourneyArt()
    private let scroll = UIScrollView()
    private var now: JourneyMap?
    private var styleKey = ""
    private var isDark = false
    private var laidOut = CGSize.zero
    private var perMile = 1.0
    private var path: [(at: Coordinate, heading: Double)] = []
    private var step = 1.0
    private var shown: [JourneyStop] = []
    private var isSettingUp = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        map.logoView.isHidden = true
        map.attributionButton.isHidden = true
        map.compassView.isHidden = true
        map.isUserInteractionEnabled = false
        map.maximumZoomLevel = 15
        map.automaticallyAdjustsContentInset = false
        map.preferredFramesPerSecond = .maximum
        map.delegate = self
        map.backgroundColor = UIColor(Look.land)
        scroll.delegate = self
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        art.isUserInteractionEnabled = false
        art.isOpaque = false
        art.backgroundColor = .clear
        for v in [map, art, scroll] { addSubview(v) }
        scroll.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap(_:))))
        clipsToBounds = true
        accessibilityIdentifier = "journey-map"
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        for v in [art, scroll] as [UIView] { v.frame = bounds }
        // The road runs a little left of the middle, which leaves room for the names on its right.
        map.frame = CGRect(x: -84, y: 0, width: bounds.width + 84, height: bounds.height)
        if bounds.size != laidOut { laidOut = bounds.size; setUp(keeping: now?.mile ?? 0) }
    }

    func show(_ next: JourneyMap, isDark: Bool, online: Bool) {
        let before = now
        now = next
        self.isDark = isDark
        let key = "\(isDark)-\(online)-\(Settings.shared.mapShows.look)"
        if key != styleKey {
            styleKey = key
            map.styleURL = MapStyle.file(MapShows(look: Settings.shared.mapShows.look, kinds: [], signs: false, towns: false), isDark: isDark, online: online)
        }
        if before == nil || before?.perMile != next.perMile || before?.isBack != next.isBack || before?.jump != next.jump || before?.stops.count != next.stops.count {
            var keep = next.mile
            if let before, before.isBack != next.isBack { keep = next.road.miles - next.mile }
            setUp(keeping: keep)
        } else if before?.picked != next.picked { place() }
    }

    private var view: Double { Double(bounds.height) / perMile }
    /// Room above the first mile and below the last one.
    private let head = 90.0, foot = 170.0

    private func setUp(keeping mile: Double) {
        guard let now, bounds.height > 100 else { return }
        isSettingUp = true
        let h = Double(bounds.height)
        perMile = max(now.perMile, (h - head - foot) * 1.02 / now.road.miles)
        // A calm line for the camera: the road itself, averaged over a part of the screen.
        let miles = now.road.miles, sigma = view * 0.17
        step = max(view / 40, 0.02)
        let n = max(2, Int((miles / step).rounded(.up)) + 1), reach = Int((sigma * 2.4 / step).rounded(.up))
        let raw = (-reach..<(n + reach)).map { i -> Coordinate in
            // Past the ends the line goes on straight, so the first and last miles don't swing around.
            let m = Double(i) * step
            if m >= 0 && m <= miles { return now.line.point(at: along(m)) }
            let end = m < 0 ? 0 : miles, inside = m < 0 ? min(-m, miles) : max(miles - (m - miles), 0)
            let e = now.line.point(at: along(end)), p = now.line.point(at: along(inside))
            return Coordinate(lon: 2 * e.lon - p.lon, lat: 2 * e.lat - p.lat)
        }
        let wide: Double = 2 * sigma * sigma
        let k: [Double] = (-reach...reach).map { (i: Int) -> Double in let far = Double(i) * step; return exp(-far * far / wide) }
        let sum: Double = k.reduce(0, +)
        let calm = (0..<n).map { i -> Coordinate in
            var x = 0.0, y = 0.0
            for j in 0..<k.count { x += raw[i + j].lon * k[j]; y += raw[i + j].lat * k[j] }
            return Coordinate(lon: x / sum, lat: y / sum)
        }
        path = calm.indices.map { i in
            let a = calm[max(i - 6, 0)], b = calm[min(i + 6, n - 1)]
            return (calm[i], a.heading(to: b))
        }
        // Choose which names fit, the important ones first, so nothing blinks while scrolling.
        let room = 31 / perMile
        var taken: [Double] = [], picks: [JourneyStop] = []
        for s in now.stops.sorted(by: { $0.weight < $1.weight }) where !taken.contains(where: { abs($0 - s.mile) < room }) { taken.append(s.mile); picks.append(s) }
        shown = picks.sorted { $0.mile < $1.mile }
        art.prepare(road: now.road, isBack: now.isBack)
        scroll.contentSize = CGSize(width: bounds.width, height: CGFloat(miles * perMile + head + foot))
        scroll.contentOffset.y = CGFloat(min(max(mile * perMile, 0), max(miles * perMile + head + foot - h, 0)))
        isSettingUp = false
        place()
    }

    private func along(_ m: Double) -> Double { now?.isBack == true ? (now?.road.miles ?? 0) - m : m }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !isSettingUp else { return }
        place()
        let m = min(max(Double(scroll.contentOffset.y) / perMile, 0), now?.road.miles ?? 0)
        if abs(m - (now?.mile ?? 0)) > view * 0.05 { now?.mile = m }
    }

    private func place() {
        guard let now, !path.isEmpty, bounds.height > 100 else { return }
        let h = Double(bounds.height), middle = (Double(scroll.contentOffset.y) + h / 2 - head) / perMile
        let x = min(max(middle / step, 0), Double(path.count - 1)), i = min(Int(x), path.count - 2), t = x - Double(i)
        let a = path[i], b = path[i + 1]
        var turn = (b.heading - a.heading + 540).truncatingRemainder(dividingBy: 360) - 180
        turn *= t
        let c = Coordinate(lon: a.at.lon + (b.at.lon - a.at.lon) * t, lat: a.at.lat + (b.at.lat - a.at.lat) * t), heading = a.heading + turn
        let past = (middle - min(max(middle, 0), now.road.miles)) * perMile
        let mpp = 1609.344 / perMile, zoom = log2(40_075_016.7 * cos(c.lat * .pi / 180) / 512 / mpp)
        // Past either end the map keeps sliding by the same amount.
        let r = heading * .pi / 180, dLat = past * mpp * cos(r) / 111_320, dLon = past * mpp * sin(r) / (111_320 * cos(c.lat * .pi / 180))
        map.setCenter(CLLocationCoordinate2D(latitude: c.lat + dLat, longitude: c.lon + dLon), zoomLevel: zoom, direction: (heading + 180).truncatingRemainder(dividingBy: 360), animated: false)
        let reach = view * 0.75
        func screen(_ m: Double) -> CGPoint { let p = now.line.point(at: m); return map.convert(CLLocationCoordinate2D(latitude: p.lat, longitude: p.lon), toPointTo: self) }
        let here = along(min(max(middle, 0), now.road.miles))
        art.items = shown.filter { abs($0.mile - here) < reach }.map { s in
            JourneyArt.Item(stop: s, at: screen(s.mile), number: Settings.shared.units.number((now.isBack ? now.road.miles - s.mile : s.mile).rounded()), isPicked: s == now.picked)
        }
        art.borders = now.detail.states.filter { abs((now.isBack ? $0.to : $0.from) - here) < reach }.map { s in (screen(now.isBack ? s.to : s.from), s.name, Settings.shared.units.text(s.miles)) }
        art.isDark = isDark
        art.setNeedsDisplay()
    }

    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
        guard let now, let source = style.source(withIdentifier: "own") as? MLNShapeSource else { return }
        let color = UIColor(Color(hex: isDark ? 0xE9EFEC : 0x17191A)).hexText
        source.shape = MLNShapeCollectionFeature(shapes: now.line.parts.map { p in
            var c = p.points.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            let f = MLNPolylineFeature(coordinates: &c, count: UInt(c.count))
            f.attributes = ["color": color, "width": 9.5, "paint": true]
            return f
        })
        if isDark { (style.layer(withIdentifier: "own-paint") as? MLNLineStyleLayer)?.lineColor = NSExpression(forConstantValue: UIColor(Color(hex: 0x17191A))) }
        place()
    }

    @objc private func tap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: self)
        let near = art.seen.min { abs($0.at.y - p.y) < abs($1.at.y - p.y) }
        now?.tapped(near.flatMap { abs($0.at.y - p.y) < 24 ? $0.stop : nil })
    }
}

/// Mile signs, names and state lines, drawn over the turning map.
private final class JourneyArt: UIView {
    struct Item { let stop: JourneyStop; let at: CGPoint; let number: String; let isPicked: Bool }
    var items: [Item] = []
    /// The ones there was room for. Only these can be tapped.
    private(set) var seen: [Item] = []
    var borders: [(CGPoint, String, String)] = []
    var isDark = false

    override init(frame: CGRect) { super.init(frame: frame); contentMode = .redraw }
    required init?(coder: NSCoder) { fatalError("not used") }
    func prepare(road: Road, isBack: Bool) {}

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let ink = UIColor(Color(hex: isDark ? 0xF2F6F4 : 0x17191A)), halo = UIColor(Color(hex: isDark ? 0x0B1713 : 0xFFFFFF)), green = UIColor(Color(hex: 0x006747)), quiet = UIColor(Color(hex: isDark ? 0xA3B3AB : 0x53605B))
        func write(_ s: String, _ font: UIFont, _ color: UIColor, at p: CGPoint, halo h: UIColor? = nil) {
            if let h { (s as NSString).draw(at: p, withAttributes: [.font: font, .strokeColor: h, .foregroundColor: h, .strokeWidth: 26]) }
            (s as NSString).draw(at: p, withAttributes: [.font: font, .foregroundColor: color])
        }
        func box(_ r: CGRect, _ radius: CGFloat, _ color: UIColor) { c.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)); c.setFillColor(color.cgColor); c.fillPath() }

        func fit(_ s: String, _ f: UIFont, _ room: CGFloat) -> String {
            var s = s
            while (s as NSString).size(withAttributes: [.font: f]).width > room, s.count > 4 { s = String(s.dropLast(s.hasSuffix("…") ? 2 : 1)).trimmingCharacters(in: .whitespaces) + "…" }
            return s
        }
        // Where the road winds, stops far apart on the road can come close on the screen. Then the bigger one stays.
        var rows: [(item: Item, name: String, font: UIFont, label: CGRect)] = []
        let inside: [Item] = items.filter { $0.at.y > -30 && $0.at.y < bounds.height + 30 }
        func key(_ i: Item) -> (Int, Double, Double) { (i.isPicked ? 0 : 1, i.stop.weight, i.stop.mile) }
        let order: [Item] = inside.sorted { key($0) < key($1) }
        for i in order where !rows.contains(where: { abs($0.item.at.y - i.at.y) < 25 }) {
            let rank: Int = if case .town(let r) = i.stop.kind { r } else { 2 }
            let font = UIFont.sign(rank == 1 || i.isPicked ? 19 : 16, rank == 3 ? .semibold : .bold), name = fit(i.stop.name, font, max(bounds.width - i.at.x - 22, 90))
            let more: CGFloat = if case .exit = i.stop.kind { bounds.width } else { (name as NSString).size(withAttributes: [.font: font]).width + 6 }
            rows.append((i, name, font, CGRect(x: i.at.x - 10, y: i.at.y - 13, width: more + 24, height: 26)))
        }

        var signs: [CGRect] = []
        for (p, name, miles) in borders.sorted(by: { $0.0.y < $1.0.y }) where p.y > -60 && p.y < bounds.height + 60 {
            c.setStrokeColor(CGColor.hex(isDark ? 0x5CC79D : 0x006747))
            c.setLineWidth(2)
            c.setLineDash(phase: 0, lengths: [6, 5])
            c.move(to: CGPoint(x: 0, y: p.y)); c.addLine(to: CGPoint(x: bounds.width, y: p.y)); c.strokePath()
            c.setLineDash(phase: 0, lengths: [])
            let a = UIFont.sign(18, .bold), b = UIFont.sign(14, .medium)
            let w1 = (name as NSString).size(withAttributes: [.font: a]).width, w2 = (miles as NSString).size(withAttributes: [.font: b]).width
            // Above its line, or else below it, where it hides neither a name nor another state.
            let spots: [CGRect] = ([-44, 8, -84, 48] as [CGFloat]).map { dy in CGRect(x: bounds.width - w1 - w2 - 48, y: p.y + dy, width: w1 + w2 + 36, height: 36) }
            let open = spots.filter { r in !signs.contains { $0.insetBy(dx: 0, dy: -2).intersects(r) } }
            guard let r = open.first(where: { r in !rows.contains { $0.label.intersects(r) } }) ?? open.first else { continue }
            // Among many exits there is no free place. There the state comes first.
            rows.removeAll { !$0.item.isPicked && $0.label.intersects(r) }
            signs.append(r)
            box(r, 6, green)
            c.addPath(CGPath(roundedRect: r.insetBy(dx: 2, dy: 2), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)); c.setStrokeColor(CGColor.hex(0xFFFFFF)); c.setLineWidth(1.4); c.strokePath()
            write(name, a, .white, at: CGPoint(x: r.minX + 13, y: r.midY - a.lineHeight / 2))
            write(miles, b, .white, at: CGPoint(x: r.minX + 23 + w1, y: r.midY - b.lineHeight / 2 + 1.5))
        }
        seen = rows.map(\.item)
        for (i, name, font, _) in rows {
            let rank: Int = if case .town(let r) = i.stop.kind { r } else { 2 }
            let numbers = UIFont.sign(i.isPicked ? 18 : 15, .bold), w = max((i.number as NSString).size(withAttributes: [.font: numbers]).width + 16, 46), high: CGFloat = i.isPicked ? 34 : 26
            let sign = CGRect(x: 12, y: i.at.y - high / 2, width: w, height: high)
            c.setStrokeColor(i.isPicked ? CGColor.hex(isDark ? 0x5CC79D : 0x006747) : quiet.cgColor.copy(alpha: 0.55)!)
            c.setLineWidth(i.isPicked ? 2.5 : 1)
            c.move(to: CGPoint(x: sign.maxX, y: i.at.y)); c.addLine(to: CGPoint(x: i.at.x - 8, y: i.at.y)); c.strokePath()
            box(sign, 5, green)
            c.addPath(CGPath(roundedRect: sign.insetBy(dx: 1.6, dy: 1.6), cornerWidth: 3.8, cornerHeight: 3.8, transform: nil)); c.setStrokeColor(CGColor.hex(0xFFFFFF)); c.setLineWidth(1); c.strokePath()
            let nw = (i.number as NSString).size(withAttributes: [.font: numbers]).width
            write(i.number, numbers, .white, at: CGPoint(x: sign.midX - nw / 2, y: sign.midY - numbers.lineHeight / 2))
            let d: CGFloat = i.isPicked ? 19 : rank == 1 ? 14 : 11, dot = CGRect(x: i.at.x - d / 2, y: i.at.y - d / 2, width: d, height: d)
            c.setFillColor(halo.cgColor); c.fillEllipse(in: dot)
            c.setStrokeColor(i.isPicked ? CGColor.hex(isDark ? 0x5CC79D : 0x006747) : ink.cgColor); c.setLineWidth(i.isPicked ? 4 : 2); c.strokeEllipse(in: dot)
            let room = bounds.width - i.at.x - 22
            write(name, font, ink, at: CGPoint(x: i.at.x + 14, y: i.at.y - font.lineHeight / 2), halo: halo)
            if case .exit = i.stop.kind, !i.stop.more.isEmpty {
                let after = (name as NSString).size(withAttributes: [.font: font]).width + 7, light = UIFont.sign(14, .medium)
                if room - after > 40 { write(fit(i.stop.more, light, room - after), light, ink, at: CGPoint(x: i.at.x + 14 + after, y: i.at.y - light.lineHeight / 2 + 0.5), halo: halo) }
            }
        }
    }
}
