import Foundation

/// Miles or kilometers, feet or meters.
public enum Units: String, Codable, Sendable, CaseIterable {
    case miles, kilometers

    public func distance(_ miles: Double) -> Double { self == .miles ? miles : miles * 1.609344 }
    public func height(_ feet: Double) -> Double { self == .miles ? feet : feet * 0.3048 }

    private static func plain(_ v: Double) -> String { Int(v.rounded()).formatted(.number.locale(Locale(identifier: "en_US"))) }

    /// "2,172"
    public func number(_ miles: Double) -> String {
        let v = distance(miles)
        return v < 9.95 && v > 0 && (v * 10).rounded().truncatingRemainder(dividingBy: 10) != 0 ? String(format: "%.1f", v) : Self.plain(v)
    }
    public var word: String { self == .miles ? "miles" : "kilometers" }
    public func word(for miles: Double) -> String { number(miles) == "1" ? (self == .miles ? "mile" : "kilometer") : word }
    /// "2,172 miles"
    public func text(_ miles: Double) -> String { number(miles) + " " + word(for: miles) }
    /// The sum of several distances as they are shown, so that it matches when somebody adds them up.
    public func total(_ miles: [Double]) -> String {
        let sum = miles.reduce(0.0) { let v = distance($1); return $0 + (v < 9.95 ? (v * 10).rounded() / 10 : v.rounded()) }
        return text(self == .miles ? sum : sum / 1.609344)
    }
    /// "11,158 feet"
    public func up(_ feet: Double) -> String { Self.plain(height(feet)) + (self == .miles ? " feet" : " meters") }
    public func upNumber(_ feet: Double) -> String { Self.plain(height(feet)) }
    public var upWord: String { self == .miles ? "feet" : "meters" }
    /// "mi", for tight places such as chart ends.
    public var brief: String { self == .miles ? "mi" : "km" }
}

public enum Words {
    /// "5th"
    public static func place(_ n: Int) -> String {
        let t = n % 100
        let end = (11...13).contains(t) ? "th" : [1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th"
        return "\(n)\(end)"
    }
    /// "1 state", "10 states"
    public static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
        "\(n.formatted(.number.locale(Locale(identifier: "en_US")))) \(n == 1 ? one : many ?? one + "s")"
    }
    /// "Denver, Kansas City and St. Louis"
    public static func list(_ items: [String]) -> String {
        guard let last = items.last else { return "" }
        return items.count == 1 ? last : items.dropLast().joined(separator: ", ") + " and " + last
    }
    public static func people(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "en_US"))) }
}
