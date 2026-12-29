import MilewayKit
import SwiftUI

/// Choices the person made. They stay on this phone.
@MainActor @Observable final class Settings {
    static let shared = Settings()
    enum Look: String, CaseIterable { case system, light, dark
        var label: String { switch self { case .system: "Same as iPhone"; case .light: "Light"; case .dark: "Dark" } }
        var scheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
    }
    private let box = UserDefaults.standard

    var units: Units { didSet { box.set(units.rawValue, forKey: "units") } }
    var look: Look { didSet { box.set(look.rawValue, forKey: "look") } }
    var mapShows: MapShows { didSet { box.set(mapShows.look.rawValue, forKey: "mapLook"); box.set(mapShows.kinds.map(\.rawValue).sorted(), forKey: "mapKinds"); box.set(mapShows.tolls, forKey: "mapTolls") } }

    /// The person has picked a road on the band, or closed the hint about it. The hint then stays away.
    var knowsBand: Bool { didSet { box.set(knowsBand, forKey: "knowsBand") } }

    private init() {
        if Launch.resets { box.removeObject(forKey: "knowsBand") }
        // Pictures of the other screens are taken as they look once the hint is gone.
        knowsBand = box.bool(forKey: "knowsBand") || (Launch.open != nil && Launch.at != "hint")
        units = Units(rawValue: box.string(forKey: "units") ?? "") ?? .miles
        look = Look(rawValue: box.string(forKey: "look") ?? "") ?? .system
        var m = MapShows()
        m.look = MapLook(rawValue: box.string(forKey: "mapLook") ?? "") ?? .standard
        if let k = box.stringArray(forKey: "mapKinds") { m.kinds = Set(k.compactMap(RoadKind.init)) }
        m.tolls = box.bool(forKey: "mapTolls")
        mapShows = m
    }

    /// Pictures of the app are taken with this on, to show what it does without a connection.
    static var staysOffline: Bool { get async { await Launch.isOffline } }
}

/// Switches used by tests and by the script that takes pictures. They do nothing in the app people get.
@MainActor enum Launch {
    #if DEBUG
    private static let box = UserDefaults.standard
    static let isOffline = box.bool(forKey: "mwOffline")
    static let isDenied = box.bool(forKey: "mwDenied")
    static let isExample = box.bool(forKey: "mwExample")
    static let open = box.string(forKey: "mwOpen")
    /// A west longitude is written W105, since a minus would read as another switch.
    static let at = box.string(forKey: "mwAt")?.replacingOccurrences(of: "W", with: "-")
    static let part = box.string(forKey: "mwPart")
    static let resets = box.bool(forKey: "mwReset")
    #else
    static let isOffline = false, isDenied = false, isExample = false, resets = false
    static let open: String? = nil, at: String? = nil, part: String? = nil
    #endif
}
