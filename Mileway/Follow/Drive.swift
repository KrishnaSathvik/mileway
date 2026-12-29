import MilewayKit
import QuartzCore
import SwiftUI

/// Something worth announcing on the way.
struct Ahead: Hashable, Identifiable {
    enum Kind { case state, city, town, tunnel, bridge, pass, park, top, end }
    let kind: Kind
    let name: String
    let text: String
    let mile: Double
    var id: String { name + "\(mile)" }
}

/// Moves along the road at an even pace.
@MainActor @Observable final class Drive {
    let road: Road, detail: RoadDetail
    let ahead: [Ahead]
    /// Changes every frame.
    private(set) var mile: Double
    /// Changes a few times a second, for words and numbers.
    private(set) var calmMile: Double
    private(set) var isPlaying = false
    private(set) var isBack: Bool
    private(set) var hasArrived = false
    /// The state just entered, for a few seconds.
    private(set) var entered: RoadDetail.StatePart?
    var pace = 1.0
    /// True while the land is still being drawn, so the drive waits.
    var isHeld = false

    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var last: CFTimeInterval = 0
    @ObservationIgnored private var enteredAt: CFTimeInterval = 0
    @ObservationIgnored private var state: RoadDetail.StatePart?
    @ObservationIgnored private var goal: Double?

    init(road: Road, detail: RoadDetail, from mile: Double, isBack: Bool, units: Units) {
        (self.road, self.detail, self.isBack) = (road, detail, isBack)
        let start = min(max(mile, 0), road.miles)
        self.mile = isBack && mile == 0 ? road.miles : start
        calmMile = isBack && mile == 0 ? road.miles : start
        ahead = Self.list(road, detail, units)
        state = detail.state(at: calmMile)
    }

    /// Miles a second. Long roads take a few minutes at 8x, short ones about a minute at 1x.
    var step: Double { min(1.3, max(road.miles / 70, 0.05)) * pace }
    var way: Double { isBack ? -1 : 1 }
    var end: Place? { isBack ? road.start : road.end }
    var start: Place? { isBack ? road.end : road.start }
    var done: Double { isBack ? road.miles - calmMile : calmMile }

    func play() {
        if hasArrived { restart() }
        isPlaying = true
        guard link == nil else { return }
        last = CACurrentMediaTime()
        let l = CADisplayLink(target: Tick(self), selector: #selector(Tick.tick))
        l.add(to: .main, forMode: .common)
        link = l
    }
    func pause() { isPlaying = false; link?.invalidate(); link = nil; calmMile = mile }
    func toggle() { isPlaying ? pause() : play() }
    func restart() { go(to: isBack ? road.miles : 0) }
    func turn() { isBack.toggle(); hasArrived = false; entered = nil; state = detail.state(at: mile) }

    func go(to m: Double) {
        mile = min(max(m, 0), road.miles)
        calmMile = mile
        hasArrived = false
        entered = nil
        state = detail.state(at: mile)
    }

    func next(_ forward: Bool) {
        let w = forward ? way : -way
        let stops = ahead.map(\.mile) + [0, road.miles]
        if let m = stops.filter({ ($0 - mile) * w > (forward ? 1.2 : 2.5) }).min(by: { abs($0 - mile) < abs($1 - mile) }) { go(to: min(max(m - way * min(0.8, road.miles / 40), 0), road.miles)) }
    }

    /// The next few things ahead, the closest first.
    func coming(_ n: Int = 1) -> [Ahead] { Array(ahead.filter { ($0.mile - calmMile) * way > 0.15 }.sorted { abs($0.mile - calmMile) < abs($1.mile - calmMile) }.prefix(n)) }

    fileprivate func tick() {
        let now = CACurrentMediaTime(), dt = min(now - last, 0.1)
        last = now
        guard isPlaying, !isHeld else { return }
        mile = min(max(mile + way * step * dt, 0), road.miles)
        if abs(mile - calmMile) > max(step * 0.12, 0.02) || mile == 0 || mile == road.miles { calmMile = mile }
        if let s = detail.state(at: mile), s != state {
            if state != nil { entered = s; enteredAt = now }
            state = s
        } else if entered != nil, now - enteredAt > 4 { entered = nil }
        if (isBack && mile <= 0) || (!isBack && mile >= road.miles) { hasArrived = true; pause() }
    }

    private final class Tick {
        weak var drive: Drive?
        init(_ d: Drive) { drive = d }
        @MainActor @objc func tick() { drive?.tick() }
    }

    private static func list(_ r: Road, _ d: RoadDetail, _ u: Units) -> [Ahead] {
        var all: [(Ahead, Double)] = []
        for s in d.states.dropFirst() { all.append((Ahead(kind: .state, name: s.name, text: "State line. \(u.text(s.miles)) of this road are in \(s.name).", mile: s.from), 0)) }
        let most = d.towns.max { $0.people < $1.people }
        for t in d.towns where t.rank < 3 || r.miles < 120 {
            let text = t == most && t.people > 50_000 ? "The biggest city on this road, with \(Words.people(t.people)) people" : t.people > 0 ? "\(Words.people(t.people)) people live here" : "In \(States.name(t.state))"
            all.append((Ahead(kind: t.rank == 1 ? .city : .town, name: t.name, text: text, mile: t.mile), t.rank == 1 ? 1 : t.rank == 2 ? 3 : 5))
        }
        for s in d.sights {
            let top = abs(s.mile - r.highestMile) < 2 && r.highestFeet > 3000 ? "Near the highest point of the road, \(u.up(Describe.round10(r.highestFeet)))" : nil
            switch s.kind {
            case .tunnel: all.append((Ahead(kind: .tunnel, name: s.name, text: top ?? "The road goes through a tunnel here", mile: s.mile), 2))
            case .pass: all.append((Ahead(kind: .pass, name: s.name, text: top ?? "\(u.up(Describe.round10(d.height(at: s.mile, of: r.miles)))) above the sea", mile: s.mile), 2))
            case .bridge where s.size > 0.4: all.append((Ahead(kind: .bridge, name: s.name, text: "A long bridge carries the road here", mile: s.mile), 2.5))
            case .np: all.append((Ahead(kind: .park, name: s.name, text: s.away < 1 ? "The road goes through the park" : "\(u.text(s.away.rounded())) from the road, in a straight line", mile: s.mile), 2.2))
            default: break
            }
        }
        if r.highestFeet > 2000, !all.contains(where: { abs($0.0.mile - r.highestMile) < 2 && [.tunnel, .pass].contains($0.0.kind) }) {
            all.append((Ahead(kind: .top, name: "Highest point", text: "\(u.up(Describe.round10(r.highestFeet))) above the sea", mile: r.highestMile), 1.5))
        }
        // The important things first; the rest only where there is room between them.
        var picks: [Ahead] = []
        for a in all.sorted(by: { $0.1 < $1.1 }) where a.0.mile > 0.3 && a.0.mile < r.miles - 0.3 {
            if !picks.contains(where: { abs($0.mile - a.0.mile) < min(4, r.miles / 14) }) { picks.append(a.0) }
        }
        return picks.sorted { $0.mile < $1.mile }
    }
}
