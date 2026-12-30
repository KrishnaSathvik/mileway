import MapLibre
import MilewayKit
import SwiftUI

/// Drives along a road from one end to the other.
struct FollowScreen: View {
    let request: FollowRequest
    @Environment(AppModel.self) private var app
    @State private var drive: Drive?

    var body: some View {
        Group { if let drive { FollowView(drive: drive, line: app.atlas.line(drive.road)) } }
            .background(Look.green.ignoresSafeArea())
            .onAppear {
                guard drive == nil, let road = app.road(request.road), let detail = app.atlas.detail(road) else { return }
                drive = Drive(road: road, detail: detail, from: request.mile, isBack: request.isReversed, units: Settings.shared.units)
                app.keep.change { $0.saw(road.id); $0.explored(road.id) }
            }
    }
}

private struct FollowView: View {
    @Bindable var drive: Drive
    let line: RoadLine
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.scenePhase) private var phase
    @State private var report = LandReport()
    @State private var isFlat = false
    @State private var isJumping = false
    @State private var note: String?
    /// Said on the first ride only.
    @State private var showsHint = false

    var body: some View {
        VStack(spacing: 0) {
            top
            ZStack {
                if isFlat { FlatFollow(drive: drive, line: line).ignoresSafeArea() } else { land }
                if let note { VStack { Text(note).font(.small).foregroundStyle(Look.ink).padding(.horizontal, 12).padding(.vertical, 8).background(Look.raised, in: .rect(cornerRadius: 8)).floats().padding(12); Spacer() } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .overlay(alignment: .bottom) { if showsHint { hint.transition(.opacity) } }
            Dashboard(drive: drive, line: line) { isJumping = true }
                .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in if showsHint { withAnimation { showsHint = false } } })
        }
        .background(alignment: .bottom) { Look.night.frame(height: 200).ignoresSafeArea() }
        .background(Look.green.ignoresSafeArea())
        .overlay { if drive.hasArrived { arrival } }
        .sheet(isPresented: $isJumping) { JumpSheet(drive: drive).presentationDetents([.medium, .large]) }
        .sensoryFeedback(.impact(weight: .medium), trigger: drive.entered?.id) { _, new in new != nil }
        .onAppear {
            if !app.isOnline { isFlat = true; note = "No connection, so here is the flat map. The 3D view comes back when you’re online." }
            if let t = Launch.at, Launch.open == "follow", let m = Double(t) { drive.go(to: m) }
            if !still, Launch.open != "follow" { drive.play() }
            drive.isHeld = !isFlat
            if !Settings.shared.knowsRide { showsHint = true; Settings.shared.knowsRide = true }
        }
        .onChange(of: report.isReady) { if report.isReady { drive.isHeld = false; note = nil } }
        .onChange(of: isFlat) { drive.isHeld = !isFlat && !report.isReady }
        .task(id: isFlat) {
            // If the land doesn't come, don't leave the person waiting.
            guard !isFlat, Launch.open != "follow" else { return }
            try? await Task.sleep(for: .seconds(12))
            if !Task.isCancelled, !isFlat, !report.isReady { isFlat = true; note = "The 3D view is slow to load, so here is the flat map." }
        }
        .task {
            guard showsHint, !Launch.isExample, !Launch.resets else { return }
            try? await Task.sleep(for: .seconds(30))
            withAnimation { showsHint = false }
        }
        .onChange(of: phase) { if phase != .active { drive.pause() } }
        .onDisappear { drive.pause(); app.keep.change { $0.followed(drive.road.id, to: drive.done) } }
        .statusBarHidden(false)
        .environment(\.locale, Locale(identifier: "en_US"))
    }

    // MARK: Top

    private var top: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { dismiss() } label: { Icon(.close).frame(width: 44, height: 44) }.accessibilityLabel("Close").accessibilityIdentifier("close-follow")
                SignView(drive.road, height: drive.road.sign.family == "name" ? 24 : 34)
                Button { drive.turn() } label: { HStack(spacing: 8) { Text(drive.road.direction(reversed: drive.isBack)).font(.sign(18, .bold)).lineLimit(1).minimumScaleFactor(0.7); Icon(.swap, size: 19) } }.accessibilityHint("Turns around")
                Spacer(minLength: 0)
                Button { note = nil; isFlat.toggle() } label: {
                    Text(isFlat ? "3D view" : "Flat map").font(.sign(15, .bold, relativeTo: .subheadline)).lineLimit(1).fixedSize().dynamicTypeSize(...DynamicTypeSize.xxLarge).padding(.horizontal, 12).frame(minHeight: 36).overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.white, lineWidth: 2) }
                }
                .accessibilityIdentifier("flat")
            }
            .padding(.leading, 4).padding(.trailing, 14)
            NextSign(drive: drive).padding(.horizontal, 12)
        }
        .foregroundStyle(.white).padding(.bottom, 8).background(Look.green)
    }

    private var hint: some View {
        HStack(spacing: 4) {
            Text("Slide along the hills below to go anywhere on the road").font(.sign(15.5, .bold, relativeTo: .subheadline)).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10).accessibilityIdentifier("ride-hint")
            Spacer(minLength: 0)
            Button { withAnimation { showsHint = false } } label: { Icon(.close, size: 18).frame(width: 44, height: 44) }.accessibilityLabel("Close this hint").accessibilityIdentifier("close-ride-hint")
        }
        .foregroundStyle(Look.ink).padding(.leading, 16).padding(.trailing, 2)
        .background(Look.raised, in: .rect(cornerRadius: Look.corner)).floats()
        .padding(.horizontal, 16).padding(.bottom, 30)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: Land

    private var land: some View {
        ZStack {
            LandLayer(drive: drive, line: line, report: report)
            if report.isReady {
                LandMarks(report: report)
            } else {
                VStack(spacing: 12) { ProgressView().tint(.white); Text("Drawing the land").font(.strong).foregroundStyle(.white) }
            }
        }
    }

    private var arrival: some View {
        let u = Settings.shared.units, r = drive.road
        return ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                GreenSign {
                    HStack(spacing: 16) {
                        SignView(r, height: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(drive.end?.name ?? r.title).font(.sign(28, .heavy, relativeTo: .title))
                            Text("The end of \(r.title)").font(.sign(16, .medium))
                        }
                    }
                }
                Text("The whole road is \(u.text(r.miles)) long\(r.states.count > 1 ? " and goes through \(r.states.count) states" : ""). Without stops the real drive takes \(Describe.hours(r.miles, r.kind)).").font(.reading)
                Button("Ride back the other way") { drive.turn(); drive.play() }.buttonStyle(MainButton())
                Button("See details") { dismiss(); app.open(.road(r.id)) }.buttonStyle(SecondButton())
                Button("Close") { dismiss() }.font(.strong).foregroundStyle(Look.ink).frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(18).background(Look.paper, in: .rect(cornerRadius: 18)).foregroundStyle(Look.ink).padding(18)
        }
        .transition(.opacity)
    }
}

/// Keeps the every-frame updates away from the rest of the screen.
private struct LandLayer: View {
    let drive: Drive
    let line: RoadLine
    let report: LandReport
    var body: some View {
        LandView(road: drive.road, line: line, mile: drive.mile, isBack: drive.isBack, pace: drive.pace, towns: drive.detail.towns.filter { $0.rank < 3 || drive.road.miles < 150 }, report: report)
            .accessibilityLabel("The land around \(drive.road.title)")
    }
}

private struct LandMarks: View {
    let report: LandReport
    var body: some View {
        ZStack {
            ForEach(report.labels, id: \.id) { l in
                VStack(spacing: 0) {
                    Text(l.name).font(.fixedSign(11 + 5 * l.near, .bold)).foregroundStyle(Look.ink).padding(.horizontal, 7).padding(.vertical, 3).background(Look.raised, in: .rect(cornerRadius: 5)).floats()
                    Rectangle().fill(Look.ink).frame(width: 1.5, height: 16)
                }
                .fixedSize().position(x: l.at.x, y: l.at.y - 20)
            }
            if let p = report.here { HereMark(size: 46, turn: report.hereTurn).position(p) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The sign above the road: what comes next, or the state just entered.
private struct NextSign: View {
    let drive: Drive
    var body: some View {
        let u = Settings.shared.units
        GreenSign {
            Group {
                if let s = drive.entered {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Now in").font(.sign(16, .medium))
                        Text(s.name).font(.sign(34, .heavy, relativeTo: .largeTitle)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(u.text(s.miles)) of \(drive.road.short) are in this state").font(.sign(15.5, .medium))
                    }
                } else if let n = drive.coming().first {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .top) {
                            Text(n.name).font(.sign(25, .heavy, relativeTo: .title)).lineLimit(2).minimumScaleFactor(0.7)
                            Spacer()
                            Text(u.text(max(abs(n.mile - drive.calmMile), 0.1).rounded(.up))).font(.sign(23, .bold, relativeTo: .title2)).monospacedDigit().lineLimit(1).fixedSize()
                        }
                        Text(n.text).font(.sign(15.5, .medium)).lineLimit(2)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack { Text(drive.end?.name ?? drive.road.title).font(.sign(25, .heavy, relativeTo: .title)); Spacer(); Text(u.text(max(drive.road.miles - drive.done, 0))).font(.sign(23, .bold, relativeTo: .title2)).monospacedDigit() }
                        Text("The end of the road").font(.sign(15.5, .medium))
                    }
                }
            }
            .frame(minHeight: 84, alignment: .topLeading)
        }
        .animation(.snappy, value: drive.entered)
        .accessibilityElement(children: .combine)
    }
}

/// Height, mile, the hills of the whole road and the controls.
private struct Dashboard: View {
    @Bindable var drive: Drive
    let line: RoadLine
    let jump: () -> Void

    var body: some View {
        let u = Settings.shared.units
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(u.upNumber(drive.detail.height(at: drive.calmMile, of: drive.road.miles))).font(.sign(25, .heavy, relativeTo: .title)).monospacedDigit().lineLimit(1).fixedSize()
                // As much as there is room for beside the two numbers.
                ViewThatFits(in: .horizontal) { Text("\(u.upWord) above sea level"); Text("\(u.upWord) high"); Text(u == .miles ? "ft" : "m") }
                    .font(.sign(15, .medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                Spacer()
                Text(u == .miles ? "Mile" : "Kilometer").font(.sign(16, .medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).fixedSize()
                Text(u.number(drive.done.rounded())).font(.sign(25, .heavy, relativeTo: .title)).monospacedDigit().lineLimit(1).fixedSize()
            }
            HillTimeline(drive: drive).frame(height: 104)
            HStack {
                Button { drive.pace = drive.pace >= 8 ? 1 : drive.pace * 2 } label: { word("Speed") { Text("\(Int(drive.pace))x").font(.sign(18, .bold)) } }.accessibilityLabel("Speed \(Int(drive.pace))").accessibilityIdentifier("speed")
                Spacer()
                Button { drive.next(false) } label: { Image(systemName: "backward.end.fill").font(.system(size: 22)).frame(width: 52, height: 50) }.accessibilityLabel("Previous stop")
                Spacer()
                Button { drive.toggle() } label: { Image(systemName: drive.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 24, weight: .bold)).foregroundStyle(Color(hex: 0x17191A)).frame(width: 78, height: 48).background(.white, in: .rect(cornerRadius: 10)) }.accessibilityLabel(drive.isPlaying ? "Pause" : "Play").accessibilityIdentifier("play")
                Spacer()
                Button { drive.next(true) } label: { Image(systemName: "forward.end.fill").font(.system(size: 22)).frame(width: 52, height: 50) }.accessibilityLabel("Next stop").accessibilityIdentifier("next-stop")
                Spacer()
                Button(action: jump) { word("Places") { Icon(.list, size: 21) } }.accessibilityLabel("Places").accessibilityHint("Go straight to a state, a city or a sight").accessibilityIdentifier("jump")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 4)
        .background { HillTop().fill(Look.night).ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { HillEdge().stroke(.white.opacity(0.9), lineWidth: 2) } }
        .padding(.top, -20)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .buttonStyle(QuietPress())
    }

    /// A control with its name under it.
    private func word<V: View>(_ name: String, @ViewBuilder _ what: () -> V) -> some View {
        VStack(spacing: 2) { what().frame(height: 25); Text(name).font(.fixedSign(11, .semibold)).foregroundStyle(.white.opacity(0.75)) }.frame(width: 56, height: 50).contentShape(.rect)
    }
}

private struct HillTop: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY + 18))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + 18), control: CGPoint(x: r.midX, y: r.minY - 18))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath()
        }
    }
}
private struct HillEdge: Shape {
    func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.minX, y: r.minY + 18)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + 18), control: CGPoint(x: r.midX, y: r.minY - 18)) } }
}

/// The hills of the whole road. White is behind you. Slide to go anywhere.
private struct HillTimeline: View {
    let drive: Drive
    var body: some View {
        let r = drive.road, d = drive.detail, at = r.miles > 0 ? drive.calmMile / r.miles : 0, back = drive.isBack
        GeometryReader { box in
            Canvas { c, size in
                let w = size.width, h = size.height - 24, top = max(r.highestFeet, 800) * 1.05, low = min(r.lowestFeet, 0), n = d.heights.count
                let x = { (s: Double) in back ? w * (1 - s) : w * s }
                var hill = Path()
                hill.move(to: CGPoint(x: x(0), y: h))
                for (i, v) in d.heights.enumerated() { hill.addLine(to: CGPoint(x: x(Double(i) / Double(max(n - 1, 1))), y: h - 4 - (v - low) / (top - low) * (h - 20))) }
                hill.addLine(to: CGPoint(x: x(1), y: h))
                hill.closeSubpath()
                c.fill(hill, with: .color(Color(hex: 0x5B6762)))
                var past = c
                past.clip(to: Path(CGRect(x: 0, y: 0, width: x(at), height: h)))
                past.fill(hill, with: .color(.white))
                var lastEnd = -20.0
                for s in d.states.sorted(by: { x($0.from) < x($1.from) }) {
                    let a = x(s.from / r.miles), b = x(s.to / r.miles), mid = (a + b) / 2, wide = abs(b - a)
                    let isHere = drive.calmMile >= s.from && drive.calmMile <= s.to
                    if min(a, b) > 1 { c.stroke(Path { $0.move(to: CGPoint(x: min(a, b), y: h + 3)); $0.addLine(to: CGPoint(x: min(a, b), y: h + 9)) }, with: .color(.white.opacity(0.6)), lineWidth: 1) }
                    let t = c.resolve(Text(wide > 70 ? s.name : s.code).font(.fixedSign(12, isHere ? .heavy : .medium)).foregroundStyle(isHere ? Color.white : Color.white.opacity(0.7)))
                    let tw = t.measure(in: size).width
                    if (wide > tw + 2 || isHere), mid - tw / 2 > lastEnd + 3 { c.draw(t, at: CGPoint(x: min(max(mid, tw / 2), w - tw / 2), y: h + 16)); lastEnd = mid + tw / 2 }
                }
                let m = x(at)
                c.fill(Path(CGRect(x: m - 1.5, y: 6, width: 3, height: h - 6)), with: .color(Look.yellow))
                c.fill(Path { $0.move(to: CGPoint(x: m, y: 0)); $0.addLine(to: CGPoint(x: m + 7, y: 7)); $0.addLine(to: CGPoint(x: m, y: 14)); $0.addLine(to: CGPoint(x: m - 7, y: 7)); $0.closeSubpath() }, with: .color(Look.yellow))
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let s = min(max(g.location.x / box.size.width, 0), 1)
                drive.go(to: (back ? 1 - s : s) * r.miles)
            })
        }
        .accessibilityElement()
        .accessibilityLabel("Place on the road")
        .accessibilityValue("\(Settings.shared.units.text(drive.done.rounded())) from \(drive.start?.name ?? "the start")")
        .accessibilityAdjustableAction { drive.go(to: drive.mile + ($0 == .increment ? 1 : -1) * drive.way * r.miles / 20) }
    }
}

/// Go straight to a state, a city or a landmark.
private struct JumpSheet: View {
    let drive: Drive
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let u = Settings.shared.units, d = drive.detail
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetTop("Go to")
                row("The start", drive.start?.full ?? "", 0) { drive.restart() }
                if d.states.count > 1 {
                    Heading("States").padding(.horizontal, Look.side).padding(.top, 20)
                    ForEach(drive.isBack ? d.states.reversed() : d.states) { s in
                        let m = drive.isBack ? s.to : s.from
                        row(s.name, u.text(s.miles), nil) { drive.go(to: m + drive.way * 0.4) }
                    }
                }
                let stops = (drive.isBack ? drive.ahead.reversed() : drive.ahead).filter { $0.kind != .state }
                if !stops.isEmpty {
                    Heading("Cities and sights").padding(.horizontal, Look.side).padding(.top, 20)
                    ForEach(stops) { a in row(a.name, "\(u == .miles ? "Mile" : "Kilometer") \(u.number((drive.isBack ? drive.road.miles - a.mile : a.mile).rounded()))", nil) { drive.go(to: a.mile - drive.way * min(2, drive.road.miles / 40)) } }
                }
            }
            .padding(.bottom, 30)
        }
        .page()
        .presentationDragIndicator(.visible)
    }

    private func row(_ name: String, _ note: String, _ mile: Double?, _ go: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button { go(); dismiss() } label: { HStack { Text(name).font(.strong); Spacer(); Text(note).font(.small).foregroundStyle(Look.quiet) }.padding(.horizontal, Look.side).frame(minHeight: 50) }.buttonStyle(QuietPress())
            Rule().padding(.leading, Look.side)
        }
    }
}

/// The same drive seen from straight above, which also works without a connection.
private struct FlatFollow: UIViewRepresentable {
    let drive: Drive
    let line: RoadLine
    @Environment(\.colorScheme) private var scheme
    @Environment(AppModel.self) private var app
    func makeUIView(context: Context) -> FlatFollowView { FlatFollowView() }
    func updateUIView(_ v: FlatFollowView, context: Context) { v.show(line.point(at: drive.mile), id: drive.road.id, pace: drive.pace, isDark: scheme == .dark, online: app.isOnline) }
}

private final class FlatFollowView: UIView, MLNMapViewDelegate {
    private let map = MLNMapView(frame: CGRect(x: 0, y: 0, width: 393, height: 400), styleURL: MapStyle.empty)
    private let mark = UIImageView(image: MarkArt.here)
    private var key = "", id = "", zoom: Double?
    override init(frame: CGRect) {
        super.init(frame: frame)
        map.logoView.isHidden = true
        map.attributionButton.isHidden = true
        map.isUserInteractionEnabled = false
        map.automaticallyAdjustsContentInset = false
        map.delegate = self
        map.backgroundColor = UIColor(Look.land)
        addSubview(map)
        addSubview(mark)
        isAccessibilityElement = true
        accessibilityLabel = "Map of where you are on the road"
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func layoutSubviews() { super.layoutSubviews(); map.frame = bounds; mark.center = CGPoint(x: bounds.midX, y: bounds.midY) }
    func show(_ c: Coordinate, id: String, pace: Double, isDark: Bool, online: Bool) {
        self.id = id
        let k = "\(isDark)-\(online)"
        if k != key { key = k; map.styleURL = MapStyle.file(MapShows(look: Settings.shared.mapShows.look), isDark: isDark, online: online) }
        let goal = 9.2 - 0.55 * log2(max(pace, 1)), z = (zoom ?? goal) + (goal - (zoom ?? goal)) * 0.06
        zoom = z
        map.setCenter(CLLocationCoordinate2D(latitude: c.lat, longitude: c.lon), zoomLevel: z, animated: false)
    }
    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
        for i in ["picked", "picked-case"] { (style.layer(withIdentifier: i) as? MLNLineStyleLayer)?.predicate = NSPredicate(format: "id == %@", id) }
    }
    func mapView(_ mapView: MLNMapView, didFailToLoadImage imageName: String) -> UIImage? {
        if imageName == "place" { return MarkArt.town(isDark: traitCollection.userInterfaceStyle == .dark) }
        if imageName == "exit" { return MarkArt.exit }
        guard let cut = imageName.firstIndex(of: "/") else { return nil }
        return SignArt.picture(RoadSign(family: String(imageName[..<cut]), text: String(imageName[imageName.index(after: cut)...])), height: 25)
    }
}
