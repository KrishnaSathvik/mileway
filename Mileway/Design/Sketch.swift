import MilewayKit
import SwiftUI

/// Outlines of the states, for small drawings that need no map.
enum Outlines {
    static let states: [String: [[Coordinate]]] = {
        guard let url = Bundle.main.url(forResource: "outlines", withExtension: "json"), let o = try? JSONDecoder().decode([String: [[Double]]].self, from: Data(contentsOf: url)) else { return [:] }
        return o.mapValues { $0.map { ring in stride(from: 0, to: ring.count - 1, by: 2).map { Coordinate(lon: ring[$0], lat: ring[$0 + 1]) } } }
    }()
    static let lower48 = states.keys.filter { $0 != "AK" && $0 != "HI" }
}

/// A small drawing of roads on the shape of the country or of some states.
struct Sketch: View {
    struct Line: Identifiable { let id: String; let points: [[Coordinate]]; var color = Look.green; var width: CGFloat = 3 }
    var lines: [Line]
    /// States to draw underneath. Nil draws the whole country.
    var states: [String]?
    /// West, south, east, north. Nil fits what is drawn.
    var box: [Double]?
    /// States drawn in green.
    var strong: Set<String> = []
    var land = Look.land
    var border = Look.paper
    var pad: CGFloat = 4

    init(_ roads: [Road], color: Color = Look.green, width: CGFloat = 3, states: [String]? = nil, box: [Double]? = nil) {
        lines = roads.map { Line(id: $0.id, points: $0.outline, color: color, width: width) }
        self.states = states
        self.box = box
    }
    init(lines: [Line], strong: Set<String> = [], states: [String]? = nil, box: [Double]? = nil) { (self.lines, self.strong, self.states, self.box) = (lines, strong, states, box) }

    var body: some View {
        Canvas { c, size in
            let codes = states ?? Outlines.lower48
            let b = box ?? (states == nil ? [-124.8, 24.4, -66.9, 49.4] : Self.fit(codes.flatMap { Outlines.states[$0] ?? [] } + lines.flatMap(\.points)))
            let mid = (b[1] + b[3]) / 2, k = cos(mid * .pi / 180), w = (b[2] - b[0]) * k, h = b[3] - b[1]
            let s = min((size.width - 2 * pad) / w, (size.height - 2 * pad) / h), ox = (size.width - w * s) / 2, oy = (size.height - h * s) / 2
            func path(_ p: [Coordinate]) -> Path { Path { q in q.addLines(p.map { CGPoint(x: ox + ($0.lon - b[0]) * k * s, y: oy + (b[3] - $0.lat) * s) }) } }
            for code in codes { for ring in Outlines.states[code] ?? [] { let p = path(ring); c.fill(p, with: .color(strong.contains(code) ? Look.greenText : land)); c.stroke(p, with: .color(border), lineWidth: 0.8) } }
            for l in lines { for p in l.points { c.stroke(path(p), with: .color(l.color), style: StrokeStyle(lineWidth: l.width, lineCap: .round, lineJoin: .round)) } }
        }
        .accessibilityHidden(true)
    }

    private static func fit(_ all: [[Coordinate]]) -> [Double] {
        var b = [180.0, 90, -180, -90]
        for p in all { for c in p { b = [min(b[0], c.lon), min(b[1], c.lat), max(b[2], c.lon), max(b[3], c.lat)] } }
        return b[0] < b[2] ? b : [-124.8, 24.4, -66.9, 49.4]
    }
}
