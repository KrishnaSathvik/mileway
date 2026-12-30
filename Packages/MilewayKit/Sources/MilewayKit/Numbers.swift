import Foundation

/// What a road number says, in plain words.
public enum Numbers {
    public struct Clue: Hashable, Sendable, Identifiable {
        /// The part of the number the clue is about, such as "0" in 70.
        public let part: String, says: String
        public var id: String { part + says }
        public init(part: String, says: String) { self.part = part; self.says = says }
    }

    public static func clues(for road: Road, parent: Road?) -> [Clue] {
        guard let n = road.digits else { return [] }
        let even = n % 2 == 0
        switch road.kind {
        case .main where road.states != ["HI"]:
            var result = [Clue(part: "\(n % 10)", says: even ? "It ends in an even number. By the rule, it runs east and west." : "It ends in an odd number. By the rule, it runs north and south.")]
            if n % 5 == 0 { result.append(Clue(part: road.number, says: "Numbers that end in 0 or 5 were kept for the longest, most important routes.")) }
            if n == 99 { return result + [Clue(part: road.number, says: "By the rule this number belongs near the Atlantic. Congress picked it for this road all the same.")] }
            result.append(Clue(part: road.number, says: even ? "East and west numbers start low in the south and grow toward the north." : "North and south numbers start low in the west and grow toward the east."))
            if let s = road.number.last, s.isLetter { result.append(Clue(part: String(s), says: splitLetter(road))) }
            return result
        case .city where n > 99:
            let family = road.states == ["HI"] ? "H-\(n % 100)" : parent.map(\.short) ?? "I-\(n % 100)", first = n / 100
            if n == 238 { return [Clue(part: "238", says: "This number breaks the rule, since there is no I-38. California asked for it because the road already was State Route 238.")] }
            var result = [Clue(part: String(format: "%02d", n % 100), says: "The last two numbers mean that it branches off \(family).")]
            result.append(Clue(part: "\(first)", says: first % 2 == 0 ? "An even first number usually means it goes around or through a city and joins an Interstate at both ends." : "An odd first number usually means it leads into a city or out to one place and ends there."))
            return result
        case .us where n <= 101:
            let way = Clue(part: "\(n % 10)", says: even ? "It ends in an even number. By the rule, it runs east and west." : "It ends in an odd number. By the rule, it runs north and south.")
            if n == 57 { return [way, Clue(part: "57", says: "The number was copied from the highway in Mexico that it meets at the border.")] }
            return [way, Clue(part: "\(n)", says: even ? "US highway numbers start low in the north and grow toward the south, the opposite of Interstates." : "US highway numbers start low in the east and grow toward the west, the opposite of Interstates.")]
        case .us:
            // These have nothing to do with the road their last two numbers point to.
            if n == 400 { return [Clue(part: "400", says: "This number breaks the rule. By the rule it would be a branch of US 0, and there is no such road.")] }
            if n == 491 { return [Clue(part: "491", says: "It was US 666 until 2003. The new number was picked because the road meets US 191.")] }
            if [163, 412, 425].contains(n) { return [Clue(part: "\(n)", says: "By the rule it would be a branch of US \(n % 100). It isn’t one, and never was.")] }
            return [Clue(part: String(format: "%02d", n % 100), says: "It began as a branch of US \(n % 100)."), Clue(part: "\(n / 100)", says: "The first number tells the branches of one road apart.")]
        case .state:
            return [Clue(part: road.number, says: "\(States.name(road.states.first ?? "")) picks its own numbers, so the same number can be a different road in the next state.")]
        default: return []
        }
    }

    private static func splitLetter(_ road: Road) -> String {
        if road.digits == 69 { return "I-69 splits in three in the south of Texas. This is the \(["E": "eastern", "W": "western"][String(road.number.suffix(1))] ?? "middle") one." }
        return switch road.number.last {
        case "E": "The E marks the eastern half of a road that splits in two."
        case "W": "The W marks the western half of a road that splits in two."
        default: "The letter tells it apart from its other half."
        }
    }

    /// True when a road breaks the odd and even rule.
    public static func breaksRule(_ road: Road) -> Bool {
        guard let n = road.digits, n < 100, road.kind == .main || road.kind == .us, !road.isLoop else { return false }
        let wide = abs(road.box[2] - road.box[0]) * 0.78, tall = abs(road.box[3] - road.box[1])
        return n % 2 == 0 ? tall > wide * 1.6 : wide > tall * 1.6
    }
}
