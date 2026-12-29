import MapLibre
import MilewayKit
import SwiftUI

/// A line a screen adds to the map.
struct MapLine: Hashable {
    var id: String
    var points: [[Coordinate]]
    var color: UIColor = .label
    var width: Double = 4
    /// White dashes down the middle, like paint on a road.
    var hasPaint = false

    static func == (a: MapLine, b: MapLine) -> Bool { a.id == b.id && a.color == b.color && a.width == b.width && a.hasPaint == b.hasPaint }
    func hash(into h: inout Hasher) { h.combine(id); h.combine(width) }
}

/// A point a screen adds to the map.
struct MapMark: Hashable {
    enum Kind: String { case end, stop, big, here }
    var at: Coordinate
    var kind: Kind = .stop
    var text = ""
    /// Shows a road sign instead of a dot.
    var sign: RoadSign?
}

extension MapMark {
    /// Spots for signs, one on each line, as far from each other as they can be.
    static func apart(_ lines: [(line: RoadLine, from: Double, to: Double)]) -> [Coordinate] {
        var placed: [Coordinate] = [], before: [Coordinate] = []
        for l in lines {
            let options = [0.5, 0.4, 0.6, 0.3, 0.7, 0.2, 0.8, 0.12, 0.88].map { l.line.point(at: l.from + (l.to - l.from) * $0) }
            var best = options[0], most = -1.0
            for (i, p) in options.enumerated() {
                let room: Double = placed.map { $0.miles(to: p) }.min() ?? 1
                // The middle of the road wins when there is little between them.
                var worth = room * (1 - Double(i) * 0.03)
                // Where two roads are one, the sign of the road that came first in the list stands there.
                if before.contains(where: { abs($0.lat - p.lat) < 0.007 && abs($0.lon - p.lon) < 0.012 && $0.miles(to: p) < 0.45 }) { worth *= 0.1 }
                if worth > most { (best, most) = (p, worth) }
            }
            placed.append(best)
            let n = min(max(Int((l.to - l.from) / 0.6), 1), 400)
            before += (0...n).map { l.line.point(at: l.from + (l.to - l.from) * Double($0) / Double(n)) }
        }
        return placed
    }
}

/// What the map should show. A new `turn` moves the camera again, even to the same spot.
struct MapAim: Hashable {
    enum Spot: Hashable { case box([Double], most: Double = 14), spot(Coordinate, zoom: Double) }
    var aim: Spot
    var turn = 0
    static let country = MapAim(aim: .box([-124.8, 24.5, -66.9, 49.4]))
}

/// The road map used on every screen.
struct RoadMap: UIViewRepresentable {
    var shows = MapShows()
    /// The green road.
    var picked: String?
    var lines: [MapLine] = []
    var marks: [MapMark] = []
    var view = MapAim.country
    /// Parts of the map that something else sits on top of.
    var covered = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
    var isInteractive = true
    var showsPerson = false
    /// What VoiceOver says for the map.
    var summary: String
    var tapped: ((Road?) -> Void)?
    /// Called when the person starts to move the map.
    var moved: (() -> Void)?
    /// Called when the map comes to rest, with the piece that can be seen (west, south, east, north) and how close it is.
    var rested: (([Double], Double) -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var app

    func makeUIView(context: Context) -> RoadMapView { RoadMapView() }
    func updateUIView(_ view: RoadMapView, context: Context) {
        view.show(self, isDark: scheme == .dark, online: app.isOnline, atlas: app.atlas, still: reduceMotion)
    }
}

final class RoadMapView: UIView, MLNMapViewDelegate {
    let map: MLNMapView
    private var now: RoadMap?
    private var atlas: Atlas?
    private var styleKey = ""
    private var ready = false
    private var aimed: (view: MapAim, size: CGSize, covered: UIEdgeInsets)?
    private var isByHand = false
    private var isDark = false
    private var still = false

    override init(frame: CGRect) {
        map = MLNMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 600), styleURL: MapStyle.empty)
        super.init(frame: frame)
        map.logoView.isHidden = true
        map.attributionButton.isHidden = true // Sources and thanks have their own page in Settings, and the Atlas carries a short credit.
        map.compassView.isHidden = true
        map.allowsRotating = false
        map.allowsTilting = false
        map.minimumZoomLevel = 1.6
        map.maximumZoomLevel = 16
        map.automaticallyAdjustsContentInset = false
        map.preferredFramesPerSecond = .maximum
        map.delegate = self
        map.tintColor = UIColor(Look.green)
        map.backgroundColor = UIColor(Look.land)
        map.setCenter(CLLocationCoordinate2D(latitude: 38, longitude: -96), zoomLevel: 2.2, animated: false)
        addSubview(map)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityTraits = .image
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        for g in map.gestureRecognizers ?? [] { if let g = g as? UITapGestureRecognizer, g.numberOfTapsRequired == 2 { tap.require(toFail: g) } }
        map.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ next: RoadMap, isDark: Bool, online: Bool, atlas: Atlas, still: Bool) {
        let before = now
        (now, self.atlas, self.still, self.isDark) = (next, atlas, still, isDark)
        accessibilityLabel = next.summary
        map.isUserInteractionEnabled = next.isInteractive || next.tapped != nil
        map.isScrollEnabled = next.isInteractive
        map.isZoomEnabled = next.isInteractive
        map.showsUserLocation = next.showsPerson
        map.backgroundColor = UIColor(Look.land)
        let key = "\(next.shows.hashValue)-\(isDark)-\(online)"
        if key != styleKey {
            styleKey = key
            ready = false
            map.styleURL = MapStyle.file(next.shows, isDark: isDark, online: online)
        } else if ready {
            if before?.picked != next.picked { pick() }
            if before?.lines != next.lines { putLines() }
            if before?.marks != next.marks { putMarks() }
        }
        aim()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        map.frame = bounds
        aim()
    }

    private func aim() {
        guard let now, bounds.width > 40, bounds.height > 40 else { return }
        if let a = aimed, a.view == now.view, a.size == bounds.size, a.covered == now.covered { return }
        // When the panel folds away because the person moves the map, the map stays where they put it.
        if isByHand, let a = aimed, a.view == now.view, a.size == bounds.size, now.covered.bottom < a.covered.bottom { aimed = (now.view, bounds.size, now.covered); return }
        isByHand = false
        let first = aimed == nil
        aimed = (now.view, bounds.size, now.covered)
        let animated = !first && !still && window != nil
        var e = now.covered
        // Very large letters on a small iPhone leave almost no map. Then the map runs on under the buttons a little.
        let lack = min(130, bounds.height * 0.5) - (bounds.height - e.top - e.bottom)
        if lack > 0 { e.top -= lack / 2; e.bottom -= lack / 2 }
        switch now.view.aim {
        case .spot(let c, let zoom):
            let mpp = 40_075_016.7 * cos(c.lat * .pi / 180) / (512 * pow(2, zoom))
            let dy = Double(e.top - e.bottom) / 2 * mpp / 111_320, dx = Double(e.left - e.right) / 2 * mpp / (111_320 * cos(c.lat * .pi / 180))
            map.setCenter(CLLocationCoordinate2D(latitude: c.lat + dy, longitude: c.lon - dx), zoomLevel: zoom, animated: animated)
        case .box(let b, let most):
            func y(_ lat: Double) -> Double { 0.5 - log(tan(.pi / 4 + lat * .pi / 360)) / (2 * .pi) }
            func lat(_ y: Double) -> Double { atan(sinh(.pi * (1 - 2 * y))) * 180 / .pi }
            let w = Double(bounds.width - e.left - e.right), h = Double(bounds.height - e.top - e.bottom)
            let spanX = max((b[2] - b[0]) / 360, 1e-6), y0 = y(b[3]), y1 = y(b[1]), spanY = max(y1 - y0, 1e-6)
            let zoom = max(min(log2(max(w, 40) / (512 * spanX)), log2(max(h, 40) / (512 * spanY)), most), map.minimumZoomLevel)
            let world = 512 * pow(2, zoom)
            let cx = (b[0] + b[2]) / 2 - Double(e.left - e.right) / 2 / world * 360, cy = (y0 + y1) / 2 - Double(e.top - e.bottom) / 2 / world
            map.setCenter(CLLocationCoordinate2D(latitude: lat(cy), longitude: cx), zoomLevel: zoom, animated: animated)
        }
    }

    // MARK: Style

    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
        guard style.source(withIdentifier: "own") != nil else { return }
        ready = true
        for (kind, picture) in MarkArt.pictures(isDark: isDark) { style.setImage(picture, forName: "mark-" + kind) }
        pick()
        putLines()
        putMarks()
    }

    /// Signs are drawn when the map first asks for them.
    func mapView(_ mapView: MLNMapView, didFailToLoadImage imageName: String) -> UIImage? {
        if imageName == "place" { return MarkArt.town(isDark: isDark) }
        if imageName == "exit" { return MarkArt.exit }
        guard let cut = imageName.firstIndex(of: "/") else { return nil }
        return SignArt.picture(RoadSign(family: String(imageName[..<cut]), text: String(imageName[imageName.index(after: cut)...])), height: 25)
    }

    private func pick() {
        for id in ["picked", "picked-case"] {
            (map.style?.layer(withIdentifier: id) as? MLNLineStyleLayer)?.predicate = NSPredicate(format: "id == %@", now?.picked ?? "")
        }
    }

    private func putLines() {
        guard let source = map.style?.source(withIdentifier: "own") as? MLNShapeSource, let now else { return }
        source.shape = MLNShapeCollectionFeature(shapes: now.lines.flatMap { line in
            line.points.filter { $0.count > 1 }.map { part in
                var c = part.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
                let f = MLNPolylineFeature(coordinates: &c, count: UInt(c.count))
                f.attributes = ["color": line.color.resolvedColor(with: traitCollection).hexText, "width": line.width, "paint": line.hasPaint]
                return f
            }
        })
    }

    private func putMarks() {
        guard let source = map.style?.source(withIdentifier: "marks") as? MLNShapeSource, let now else { return }
        let south = now.marks.filter { $0.kind == .end }.map(\.at.lat)
        source.shape = MLNShapeCollectionFeature(shapes: now.marks.map { mark in
            let f = MLNPointFeature()
            f.coordinate = CLLocationCoordinate2D(latitude: mark.at.lat, longitude: mark.at.lon)
            f.attributes = ["image": mark.sign?.id ?? "mark-" + mark.kind.rawValue, "text": mark.text, "size": mark.sign == nil ? 1 : mark.kind == .big ? 1.3 : 0.95,
                            "under": mark.kind == .end && south.count > 1 && mark.at.lat == south.min()]
            return f
        })
    }

    // MARK: Touch

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard let now, let tell = now.tapped else { return }
        let p = g.location(in: map)
        let ids: Set<String> = ["interstate", "city", "us", "state", "interstate-signs", "city-signs", "us-signs", "state-signs"]
        for reach in [6.0, 16.0] {
            let found = map.visibleFeatures(in: CGRect(x: p.x - reach, y: p.y - reach, width: reach * 2, height: reach * 2), styleLayerIdentifiers: ids)
                .compactMap { $0.attribute(forKey: "id") as? String }.compactMap { atlas?[$0] }
            if !found.isEmpty {
                // Where roads share the ground, the bigger one wins, and a second tap goes to the next one.
                var seen = Set<String>()
                let sorted = found.filter { seen.insert($0.id).inserted }.sorted { Self.weight($0) < Self.weight($1) }
                if let i = sorted.firstIndex(where: { $0.id == now.picked }), sorted.count > 1 { tell(sorted[(i + 1) % sorted.count]) } else { tell(sorted[0]) }
                return
            }
        }
        tell(nil)
    }

    private static func weight(_ r: Road) -> Double {
        ([.main: 0, .city: 1, .toll: 2, .scenic: 3, .us: 4, .historic: 6, .state: 5][r.kind] ?? 7) - min(r.miles, 3000) / 3001
    }

    func mapView(_ mapView: MLNMapView, regionWillChangeWith reason: MLNCameraChangeReason, animated: Bool) {
        if !reason.intersection([.gesturePan, .gesturePinch, .gestureZoomIn, .gestureZoomOut, .gestureOneFingerZoom]).isEmpty { isByHand = true; now?.moved?() }
    }

    func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
        guard let now, now.rested != nil, bounds.width > 40 else { return }
        let e = now.covered
        let open = CGRect(x: 0, y: e.top, width: bounds.width, height: max(bounds.height - e.top - e.bottom, 40))
        let b = map.convert(open, toCoordinateBoundsFrom: map), zoom = map.zoomLevel
        // The screen may be in the middle of an update, so the answer waits a moment.
        DispatchQueue.main.async { [weak self] in self?.now?.rested?([b.sw.longitude, b.sw.latitude, b.ne.longitude, b.ne.latitude], zoom) }
    }

    func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
        annotation is MLNUserLocation ? HereAnnotation(reuseIdentifier: "here") : nil
    }
}

/// Where the person is: the yellow sign.
private final class HereAnnotation: MLNUserLocationAnnotationView {
    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 34, height: 34))
        layer.contents = MarkArt.here.cgImage
        layer.contentsScale = 3
    }
    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 34, height: 34)
        layer.contents = MarkArt.here.cgImage
        layer.contentsScale = 3
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func update() {}
}

/// The small pictures that mark points on the map.
enum MarkArt {
    private static func image(_ size: CGFloat, _ draw: (CGContext) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 3
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: f).image { draw($0.cgContext) }
    }
    private static func ring(_ size: CGFloat, _ inside: UIColor, _ outside: UIColor, _ width: CGFloat) -> UIImage {
        image(size) { c in
            let r = CGRect(x: width / 2 + 0.5, y: width / 2 + 0.5, width: size - width - 1, height: size - width - 1)
            c.setFillColor(inside.cgColor)
            c.fillEllipse(in: r)
            c.setStrokeColor(outside.cgColor)
            c.setLineWidth(width)
            c.strokeEllipse(in: r)
        }
    }
    private static func ink(_ dark: Bool) -> UIColor { UIColor(Color(hex: dark ? 0xF2F6F4 : 0x17191A)) }
    private static func paper(_ dark: Bool) -> UIColor { UIColor(Color(hex: dark ? 0x0B1713 : 0xFFFFFF)) }
    static func town(isDark: Bool) -> UIImage { ring(9, paper(isDark), ink(isDark), 1.7) }
    static let exit: UIImage = image(12) { c in
        c.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 12, height: 12), cornerWidth: 3, cornerHeight: 3, transform: nil))
        c.setFillColor(CGColor.hex(0x006747))
        c.fillPath()
    }.resizableImage(withCapInsets: UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4), resizingMode: .stretch)
    static let here: UIImage = image(34) { c in
        c.translateBy(x: 17, y: 17)
        c.rotate(by: .pi / 4)
        let r = CGRect(x: -11.5, y: -11.5, width: 23, height: 23)
        c.addPath(CGPath(roundedRect: r, cornerWidth: 4, cornerHeight: 4, transform: nil))
        c.setFillColor(CGColor.hex(0x17191A))
        c.fillPath()
        c.addPath(CGPath(roundedRect: r.insetBy(dx: 1.6, dy: 1.6), cornerWidth: 3, cornerHeight: 3, transform: nil))
        c.setFillColor(CGColor.hex(0xFFCD00))
        c.fillPath()
        c.setFillColor(CGColor.hex(0x17191A))
        c.fillEllipse(in: CGRect(x: -4, y: -4, width: 8, height: 8))
    }
    static func pictures(isDark: Bool) -> [(String, UIImage)] {
        let green = UIColor(Color(hex: isDark ? 0x3FB98A : 0x006747))
        return [("end", ring(17, paper(isDark), green, 3.6)), ("stop", ring(11, paper(isDark), ink(isDark), 2)), ("big", ring(14, paper(isDark), ink(isDark), 2.6)), ("here", here)]
    }
}

extension UIColor {
    var hexText: String {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }
}
