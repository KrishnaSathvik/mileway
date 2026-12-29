import Foundation

public enum States {
    public static let names: [String: String] = [
        "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas", "CA": "California", "CO": "Colorado", "CT": "Connecticut",
        "DE": "Delaware", "DC": "Washington, D.C.", "FL": "Florida", "GA": "Georgia", "HI": "Hawaii", "ID": "Idaho", "IL": "Illinois",
        "IN": "Indiana", "IA": "Iowa", "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
        "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi", "MO": "Missouri", "MT": "Montana", "NE": "Nebraska",
        "NV": "Nevada", "NH": "New Hampshire", "NJ": "New Jersey", "NM": "New Mexico", "NY": "New York", "NC": "North Carolina",
        "ND": "North Dakota", "OH": "Ohio", "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania", "RI": "Rhode Island",
        "SC": "South Carolina", "SD": "South Dakota", "TN": "Tennessee", "TX": "Texas", "UT": "Utah", "VT": "Vermont", "VA": "Virginia",
        "WA": "Washington", "WV": "West Virginia", "WI": "Wisconsin", "WY": "Wyoming",
    ]
    public static let codes: [String] = names.keys.sorted { names[$0]! < names[$1]! }
    public static func name(_ code: String) -> String { names[code] ?? code }

    /// "Colorado", "Colorado and Utah", "Colorado, Utah and Kansas", or "10 states" when there are many.
    public static func list(_ codes: [String], most: Int = 4) -> String {
        let n = codes.map(name)
        if n.count > most { return "\(n.count) states" }
        guard let last = n.last else { return "" }
        return n.count == 1 ? last : n.dropLast().joined(separator: ", ") + " and " + last
    }

    static let find: [String: String] = Dictionary(uniqueKeysWithValues: names.map { ($0.value.lowercased(), $0.key) })
    public static func code(for text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces).lowercased()
        if let c = find[t] { return c }
        let up = t.uppercased()
        return names[up] != nil ? up : (t == "washington dc" || t == "d.c." ? "DC" : nil)
    }
}
