import Foundation

/// The exact line of a road on the ground, with a mile for each point.
public struct RoadLine: Sendable {
    public struct Part: Sendable {
        public let points: [Coordinate]
        public let miles: [Double]
    }
    public let parts: [Part]
    public let miles: Double

    init(points: [[Coordinate]], bounds: [Double], total: Double) {
        var parts: [Part] = []
        for (i, p) in points.enumerated() where p.count > 1 {
            var along: [Double] = [0]
            along.reserveCapacity(p.count)
            for j in 1..<p.count { along.append(along[j - 1] + p[j - 1].miles(to: p[j])) }
            let from = i < bounds.count ? bounds[i] : 0, to = i + 1 < bounds.count ? bounds[i + 1] : total
            let scale = (to - from) / max(along.last!, 1e-9)
            parts.append(Part(points: p, miles: along.map { from + $0 * scale }))
        }
        self.parts = parts
        miles = total
    }

    private func locate(_ mile: Double) -> (part: Int, index: Int, share: Double) {
        guard !parts.isEmpty else { return (0, 0, 0) }
        let k = parts.firstIndex { mile <= $0.miles.last! } ?? parts.count - 1
        let m = parts[k].miles
        var lo = 0, hi = m.count - 1
        while hi - lo > 1 { let mid = (lo + hi) / 2; if m[mid] <= mile { lo = mid } else { hi = mid } }
        return (k, lo, min(max((mile - m[lo]) / max(m[hi] - m[lo], 1e-9), 0), 1))
    }

    public func point(at mile: Double) -> Coordinate {
        let (k, i, t) = locate(mile)
        guard parts.indices.contains(k) else { return Coordinate(lon: -98, lat: 39) }
        let a = parts[k].points[i], b = parts[k].points[i + 1]
        return Coordinate(lon: a.lon + (b.lon - a.lon) * t, lat: a.lat + (b.lat - a.lat) * t)
    }

    /// Which way the road runs at a mile, looking a little behind and ahead so small bends don't count.
    public func heading(at mile: Double, over span: Double = 1) -> Double {
        let a = max(0, mile - span / 2), b = min(miles, mile + span / 2)
        return point(at: a).heading(to: point(at: b))
    }

    /// The piece between two miles, in order.
    public func piece(from: Double, to: Double) -> [[Coordinate]] {
        let (a, b) = (min(from, to), max(from, to))
        return parts.compactMap { part in
            guard let first = part.miles.first, let last = part.miles.last, last > a, first < b else { return nil }
            var line: [Coordinate] = []
            if a > first { line.append(point(at: a)) }
            var i = lowerBound(part.miles, a)
            while i < part.miles.count, part.miles[i] <= b { line.append(part.points[i]); i += 1 }
            if b < last { line.append(point(at: b)) }
            return line.count > 1 ? line : nil
        }
    }

    private func lowerBound(_ m: [Double], _ v: Double) -> Int {
        var lo = 0, hi = m.count
        while lo < hi { let mid = (lo + hi) / 2; if m[mid] < v { lo = mid + 1 } else { hi = mid } }
        return lo
    }

    /// Whether any of the road lies inside a box of west, south, east and north.
    public func passes(through box: [Double]) -> Bool {
        for part in parts {
            for i in 0..<(part.points.count - 1) {
                let a = part.points[i], b = part.points[i + 1]
                if max(a.lon, b.lon) < box[0] || min(a.lon, b.lon) > box[2] || max(a.lat, b.lat) < box[1] || min(a.lat, b.lat) > box[3] { continue }
                // Cuts the piece off at each side of the box. Something is left when it passes through.
                var from = 0.0, to = 1.0
                let dx = b.lon - a.lon, dy = b.lat - a.lat
                if dx != 0 { let one = (box[0] - a.lon) / dx, two = (box[2] - a.lon) / dx; from = max(from, min(one, two)); to = min(to, max(one, two)) }
                if dy != 0 { let one = (box[1] - a.lat) / dy, two = (box[3] - a.lat) / dy; from = max(from, min(one, two)); to = min(to, max(one, two)) }
                if from <= to { return true }
            }
        }
        return false
    }

    /// The nearest spot on the road and how far away it is, both in miles.
    public func nearest(to c: Coordinate) -> (mile: Double, away: Double) {
        let k = cos(c.lat * .pi / 180)
        var best = (mile: 0.0, away: Double.infinity)
        for part in parts {
            for i in 0..<(part.points.count - 1) {
                let a = part.points[i], b = part.points[i + 1]
                let ax = (a.lon - c.lon) * k, ay = a.lat - c.lat, bx = (b.lon - c.lon) * k, by = b.lat - c.lat
                let dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy
                let t = l > 0 ? min(max(-(ax * dx + ay * dy) / l, 0), 1) : 0
                let x = ax + dx * t, y = ay + dy * t, d = (x * x + y * y).squareRoot() * 69.09
                if d < best.away { best = (part.miles[i] + (part.miles[i + 1] - part.miles[i]) * t, d) }
            }
        }
        return best
    }
}
