import Foundation

/// Plain sentences built from what is known about a road.
public enum Describe {
    public static func round10(_ v: Double) -> Double { (v / 10).rounded() * 10 }

    /// One or two sentences that say what is special about the road.
    public static func lead(_ r: Road, _ d: RoadDetail, _ atlas: Atlas, _ units: Units) -> String {
        if r.id == "I-695-MD" { return "It goes around Baltimore, with a break since the Key Bridge fell in 2024." }
        if r.isLoop { return "It goes all the way around \(r.place?.name ?? r.stateNames) and ends where it began." }
        var parts: [String] = []
        let big = d.towns.filter { $0.rank == 1 }.map(\.name)
        let top = atlas.town(near: atlas.line(r).point(at: r.highestMile), within: 40)
        let rise = r.highestFeet - r.lowestFeet
        if rise > 2500, r.miles > 40 {
            parts.append("It climbs to \(units.up(r.topFeet))\(top.map { " near \($0.name), \(States.name($0.state))" } ?? "").")
        }
        let middle = big.filter { $0 != r.start?.name && $0 != r.end?.name }
        if middle.count > 1 { parts.append("On the way it passes \(Words.list(Array(middle.prefix(3)))).") }
        else if parts.isEmpty, let one = middle.first { parts.append("It links \(r.start?.name ?? r.stateNames) and \(r.end?.name ?? r.stateNames) by way of \(one).") }
        if parts.isEmpty {
            if r.miles < 12, let p = r.place { parts.append("A short road of \(units.text(r.miles)) in \(p.name).") }
            else if r.states.count == 1 { parts.append("It never leaves \(r.stateNames).") }
            else { parts.append("It crosses \(r.stateNames).") }
        }
        return parts.joined(separator: " ")
    }

    /// A sentence for each hour of road, for the summary under the height drawing.
    public static func land(_ r: Road, _ d: RoadDetail, _ units: Units) -> String {
        let c = d.climb, flat = r.highestFeet - r.lowestFeet
        if flat < 300 { return "Almost flat from one end to the other. The highest and lowest points are only \(units.up(round10(flat))) apart." }
        return "From one end to the other it climbs about \(units.up((c.up / 100).rounded() * 100)) in all and comes down about \(units.up((c.down / 100).rounded() * 100))."
    }

    /// Where the road stands among roads of its own sort.
    public static func rank(_ r: Road, by ranking: Ranking, in atlas: Atlas) -> Int? {
        ranking.order(atlas.roads.filter { $0.kind == r.kind }).firstIndex(of: r).map { $0 + 1 }
    }

    /// Hours at a steady 65 miles an hour, 50 on older roads. Only meant to give a feel for the size of a road.
    public static func hours(_ miles: Double, _ kind: RoadKind) -> String {
        let h = miles / (kind.isInterstate || kind == .toll ? 65 : 50)
        if h < 0.9 { return "about \(max(5, Int((h * 60 / 5).rounded()) * 5)) minutes" }
        let n = Int(h.rounded())
        return n == 1 ? "about an hour" : "about \(n) hours"
    }
}
