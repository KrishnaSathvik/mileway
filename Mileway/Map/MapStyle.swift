import MapLibre
import MilewayKit
import SwiftUI

enum MapLook: String, CaseIterable, Codable {
    case standard, satellite, plain
    var label: String {
        switch self {
        case .standard: "Hills"
        case .satellite: "Satellite"
        case .plain: "Roads only"
        }
    }
}

/// What the map shows.
struct MapShows: Hashable {
    var look = MapLook.standard
    var kinds: Set<RoadKind> = [.main, .city, .us, .toll, .scenic, .historic, .state]
    var tolls = false
    var signs = true
    var towns = true
}

/// Fills in the map's look, which ships as two files: map-light.json and map-dark.json.
enum MapStyle {
    static let empty: URL = write(["version": 8, "sources": [String: Any](), "layers": [Any]()], name: "empty")
    private static let templates: [Bool: [String: Any]] = {
        var result: [Bool: [String: Any]] = [:]
        for dark in [false, true] {
            guard let url = Bundle.main.url(forResource: dark ? "map-dark" : "map-light", withExtension: "json"), var text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            func tiles(_ name: String) -> String { "mbtiles://" + (Bundle.main.path(forResource: name, ofType: "mbtiles") ?? "") }
            text = text.replacingOccurrences(of: "{hills}", with: tiles("hills")).replacingOccurrences(of: "{atlas}", with: tiles("atlas"))
                .replacingOccurrences(of: "{glyphs}", with: Bundle.main.bundleURL.absoluteString.trimmingCharacters(in: ["/"]))
            result[dark] = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
        }
        return result
    }()

    static func file(_ shows: MapShows, isDark: Bool, online: Bool) -> URL {
        guard var style = templates[isDark], var layers = style["layers"] as? [[String: Any]], var sources = style["sources"] as? [String: Any] else { return empty }
        // Roads that are switched off are left out of every layer that draws or names them.
        // A plain set of names: Xcode 26 on macOS 15 turned a shorter way of writing this into code that crashed.
        let wanted = Set(shows.kinds.map { $0.rawValue })
        for i in layers.indices {
            guard let filter = layers[i]["filter"] as? [Any], filter.count == 3, let literal = filter[2] as? [Any], let kinds = literal.last as? [String], filter[0] as? String == "in" else { continue }
            // "q" leaves a highway's sign out where a bigger road shares its way. With the Interstates switched off, it shows all along.
            let key: Any = wanted.contains("main") ? filter[1] : (["get", "k"] as Any)
            layers[i]["filter"] = ["in", key, ["literal", kinds.filter { wanted.contains($0) }]] as [Any]
        }
        func set(_ id: String, _ group: String, _ key: String, _ value: Any) {
            guard let i = layers.firstIndex(where: { $0["id"] as? String == id }) else { return }
            var g = layers[i][group] as? [String: Any] ?? [:]
            g[key] = value
            layers[i][group] = g
        }
        func insert(_ layer: [String: Any], after id: String) {
            let i = layers.firstIndex { $0["id"] as? String == id } ?? 0
            layers.insert(layer, at: i + 1)
        }
        if shows.tolls { set("toll", "layout", "visibility", "visible") }
        if !shows.signs { layers.removeAll { ($0["id"] as? String ?? "").hasSuffix("-signs") } }
        if !shows.towns { layers.removeAll { ["places", "cities", "parks", "state-names", "exits"].contains($0["id"] as? String ?? "") } }
        switch shows.look {
        case .standard:
            if online {
                // Closer than the hills that come with the app: the same drawing, made on the phone.
                sources["near-hills"] = ["type": "raster", "tiles": [ReliefTiles.template], "tileSize": 256, "minzoom": 8, "maxzoom": 13] as [String: Any]
                insert(["id": "near-hills", "type": "raster", "source": "near-hills", "minzoom": 7.4,
                        "paint": (isDark ? ["raster-opacity": 0.15, "raster-contrast": 0.45, "raster-fade-duration": 200] : ["raster-fade-duration": 200]) as [String: Any]], after: "hills")
                if isDark { set("hills", "paint", "raster-opacity", ["interpolate", ["linear"], ["zoom"], 7.4, 0.15, 7.9, 0.02] as [Any]) }
            }
        case .satellite:
            sources["photos"] = ["type": "raster", "tiles": ["https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/{z}/{y}/{x}"], "tileSize": 256, "maxzoom": 16] as [String: Any]
            insert(["id": "photos", "type": "raster", "source": "photos", "paint": ["raster-saturation": -0.15, "raster-brightness-max": isDark ? 0.75 : 1] as [String: Any]], after: "hills")
            layers.removeAll { ["water", "abroad"].contains($0["id"] as? String ?? "") }
        case .plain:
            layers.removeAll { $0["id"] as? String == "hills" }
            set("land", "paint", "background-color", isDark ? "#141C19" : "#F4F7F5")
        }
        if online, shows.look != .satellite { sources["streets"] = Streets.source; for l in Streets.layers(isDark: isDark).reversed() { insert(l, after: "state-lines") } }
        // Room for the lines and marks a screen adds itself.
        let nothing: [String: Any] = ["type": "FeatureCollection", "features": [Any]()]
        sources["own"] = ["type": "geojson", "data": nothing, "tolerance": 0.15] as [String: Any]
        sources["marks"] = ["type": "geojson", "data": nothing] as [String: Any]
        let round: [String: Any] = ["line-cap": "round", "line-join": "round"]
        let width: (Double) -> [Any] = { more in ["interpolate", ["linear"], ["zoom"], 3, ["+", ["*", ["get", "width"], 0.7], more], 7, ["+", ["get", "width"], more], 13, ["+", ["*", ["get", "width"], 2.2], more]] }
        let own: [[String: Any]] = [
            ["id": "own-case", "type": "line", "source": "own", "layout": round, "paint": ["line-color": isDark ? "#0B1713" : "#FFFFFF", "line-width": width(3)] as [String: Any]],
            ["id": "own", "type": "line", "source": "own", "layout": round, "paint": ["line-color": ["get", "color"], "line-width": width(0)] as [String: Any]],
            ["id": "own-paint", "type": "line", "source": "own", "filter": ["==", ["get", "paint"], true] as [Any], "paint": ["line-color": "#FFFFFF", "line-width": ["*", ["get", "width"], 0.22] as [Any], "line-dasharray": [6, 7]] as [String: Any]],
        ]
        for l in own.reversed() { insert(l, after: "picked") }
        // Names go above their mark, or below it for the southern end of a road, so they don't hide the road.
        for isUnder in [false, true] {
            layers.append(["id": isUnder ? "marks-under" : "marks", "type": "symbol", "source": "marks", "filter": ["==", ["get", "under"], isUnder] as [Any], "layout": [
                "icon-image": ["get", "image"], "icon-size": ["get", "size"], "icon-allow-overlap": true, "icon-ignore-placement": false,
                "text-field": ["get", "text"], "text-font": ["OverpassExtraBold"], "text-size": 14, "text-optional": true, "text-variable-anchor": isUnder ? ["top", "bottom", "left", "right"] : ["bottom", "top", "left", "right"], "text-radial-offset": 0.9, "text-justify": "auto", "text-max-width": 9,
            ] as [String: Any], "paint": ["text-color": isDark ? "#F2F6F4" : "#17191A", "text-halo-color": isDark ? "#0B1713" : "#FFFFFF", "text-halo-width": 2] as [String: Any]])
        }
        #if DEBUG
        // For finding what in the look upsets the map: leaves out layers by a part of their name.
        if let out = UserDefaults.standard.string(forKey: "mwWithout")?.split(separator: ",") {
            layers.removeAll { l in out.contains { (l["id"] as? String ?? "").contains($0) || l["type"] as? String == String($0) } }
        }
        #endif
        style["layers"] = layers
        style["sources"] = sources
        return write(style, name: "map-\(shows.hashValue)-\(isDark)-\(online)")
    }

    private static func write(_ style: [String: Any], name: String) -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "styles", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "\(name).json")
        try? JSONSerialization.data(withJSONObject: style).write(to: url, options: .atomic)
        return url
    }
}

/// Small streets for close-up views, from OpenFreeMap. Only used with a connection.
private enum Streets {
    static let source: [String: Any] = ["type": "vector", "url": "https://tiles.openfreemap.org/planet"]
    static func layers(isDark: Bool) -> [[String: Any]] {
        let small = isDark ? "#33423C" : "#D5DDD8", mid = isDark ? "#475A52" : "#B9C6BF", words = isDark ? "#8FA39A" : "#6F7E76", halo = isDark ? "#0B1713" : "#FFFFFF"
        func width(_ stops: [Double]) -> [Any] { ["interpolate", ["exponential", 1.5], ["zoom"]] + stops.map { $0 as Any } }
        func line(_ id: String, _ classes: [String], _ color: String, _ stops: [Double], _ from: Double) -> [String: Any] {
            ["id": id, "type": "line", "source": "streets", "source-layer": "transportation", "minzoom": from, "filter": ["in", ["get", "class"], ["literal", classes]] as [Any],
             "layout": ["line-cap": "round", "line-join": "round"], "paint": ["line-color": color, "line-width": width(stops)] as [String: Any]]
        }
        return [
            line("lanes", ["minor", "service", "tertiary"], small, [11, 0.4, 13, 1.4, 15, 4, 17, 11], 11),
            line("streets", ["secondary", "primary", "trunk"], mid, [9, 0.6, 11, 1.4, 13, 3, 15, 7, 17, 16], 9),
            ["id": "street-names", "type": "symbol", "source": "streets", "source-layer": "transportation_name", "minzoom": 12.5,
             "layout": ["symbol-placement": "line", "text-field": ["coalesce", ["get", "name:en"], ["get", "name"]] as [Any], "text-font": ["OverpassMedium"], "text-size": 12, "symbol-spacing": 260] as [String: Any],
             "paint": ["text-color": words, "text-halo-color": halo, "text-halo-width": 1.4] as [String: Any]],
        ]
    }
}
