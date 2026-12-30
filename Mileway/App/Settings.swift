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

    /// The day the person left the welcome screen. Nothing until then.
    var startedOn: Date? { didSet { box.set(startedOn?.timeIntervalSince1970, forKey: "startedOn") } }
    /// The person has seen what the hills under the ride are for.
    var knowsRide: Bool { didSet { box.set(knowsRide, forKey: "knowsRide") } }

    private init() {
        if Launch.resets { for key in ["knowsBand", "startedOn", "knowsRide"] { box.removeObject(forKey: key) } }
        // Pictures of the other screens are taken as they look once the hint is gone.
        knowsBand = box.bool(forKey: "knowsBand") || (Launch.open != nil && Launch.at != "hint")
        var day = (box.object(forKey: "startedOn") as? Double).map(Date.init(timeIntervalSince1970:))
        // Pictures of other screens leave the welcome out. The hint belongs to the first day.
        if day == nil, let open = Launch.open, open != "welcome" { day = Launch.at == "hint" ? .now : .distantPast }
        startedOn = day
        knowsRide = box.bool(forKey: "knowsRide") || (Launch.open != nil && !Launch.isExample)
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

    /// Goes down a page by so many screenfuls, for pictures of the lower parts.
    static func goDown() async {
        let n = CGFloat(box.double(forKey: "mwDown"))
        guard n > 0 else { return }
        try? await Task.sleep(for: .seconds(2.5))
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        func lists(_ v: UIView) -> [UIScrollView] {
            guard !v.isHidden, v.alpha > 0.1 else { return [] }
            return ((v as? UIScrollView).map { [$0] } ?? []) + v.subviews.flatMap(lists)
        }
        // The last one lies on top.
        guard let list = windows.flatMap(lists).last(where: { $0.bounds.height > 260 && $0.bounds.width > 250 && $0.window != nil && $0.contentSize.height > $0.bounds.height + 8 }) else { return }
        // Long lists grow while they are read, so it goes step by step.
        for i in 1...max(Int(n), 1) {
            let most = list.contentSize.height - list.bounds.height + list.adjustedContentInset.bottom
            list.setContentOffset(CGPoint(x: 0, y: min(CGFloat(i) * list.bounds.height * 0.86, max(most, 0))), animated: false)
            try? await Task.sleep(for: .milliseconds(350))
        }
    }
    #else
    static let isOffline = false, isDenied = false, isExample = false, resets = false
    static let open: String? = nil, at: String? = nil, part: String? = nil
    static func goDown() async {}
    #endif
}
