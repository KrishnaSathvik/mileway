import MilewayKit
import SwiftUI

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isErasing = false
    @State private var showsThanks = false
    @State private var showsWelcome = false

    var body: some View {
        @Bindable var settings = Settings.shared
        VStack(spacing: 0) {
            SheetTop("Settings")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    title("Distances and heights")
                    Choice(options: [(Units.miles, "Miles and feet"), (.kilometers, "Kilometers and meters")], value: $settings.units, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner))
                    title("Colors")
                    Choice(options: Settings.Look.allCases.map { ($0, $0.label) }, value: $settings.look, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner))
                    title("The map")
                    Choice(options: MapLook.allCases.map { ($0, $0.label) }, value: $settings.mapShows.look, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner))

                    title("Your privacy")
                    Text("Everything you save, your lists and your passport stay on this iPhone. There is no account, and nobody else can see them. If you delete the app, they are gone.").font(.reading).lineSpacing(3)
                    Text("All the roads work without a connection. The smallest streets, the satellite pictures and the 3D mountains come from the internet.").font(.reading).lineSpacing(3).padding(.top, 10)
                    Text("Your location is used only while “What road am I on?” is open. Mileway doesn’t keep it or pass it on. The map of the place you look at may be loaded from the internet.").font(.reading).lineSpacing(3).padding(.top, 10)

                    Button { showsWelcome = true } label: { HStack { Text("What Mileway does").font(.strong); Spacer(); Icon(.next, size: 18).foregroundStyle(Look.quiet) }.foregroundStyle(Look.ink).frame(minHeight: 54) }.buttonStyle(QuietPress()).padding(.top, 24).accessibilityIdentifier("what-it-does")
                    Rule()
                    Button { showsThanks = true } label: { HStack { Text("Where the facts and maps come from").font(.strong); Spacer(); Icon(.next, size: 18).foregroundStyle(Look.quiet) }.foregroundStyle(Look.ink).frame(minHeight: 54) }.buttonStyle(QuietPress()).accessibilityIdentifier("thanks")
                    Rule()
                    Button { isErasing = true } label: { HStack { Text("Erase everything I saved").font(.strong).foregroundStyle(Color(light: 0xAF1E2D, dark: 0xF08A93)); Spacer() }.frame(minHeight: 54) }.buttonStyle(QuietPress()).accessibilityIdentifier("erase")
                    Rule()
                    Text("Mileway \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")").font(.small).foregroundStyle(Look.quiet).padding(.top, 18)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 40)
            }
        }
        .page()
        .preferredColorScheme(settings.look.scheme)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showsThanks) { ThanksPage() }
        .sheet(isPresented: $showsWelcome) { WelcomeScreen(isAgain: true) { showsWelcome = false } }
        .confirmationDialog("Erase everything you saved?", isPresented: $isErasing, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { app.keep.eraseAll() }
        } message: { Text("Saved roads, lists, your passport and past searches will be gone. This can’t be undone.") }
    }

    private func title(_ t: String) -> some View { Heading(t).padding(.top, 28).padding(.bottom, 10) }
}

/// Credits, in the words their owners ask for.
struct ThanksPage: View {
    @Environment(\.openURL) private var openURL
    @State private var showsTexts = false
    var body: some View {
        VStack(spacing: 0) {
            SheetTop("Where it comes from")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mileway is made with public data and with the work of many people who share theirs. Thank you.").font(.lead).lineSpacing(3).padding(.top, 12).padding(.bottom, 8)
                    item("Roads, towns, exits and parks", "© OpenStreetMap contributors, through Overture Maps. Open Database License, which also covers the road data in this app.", "https://www.openstreetmap.org/copyright")
                    item("Official lengths and history", "The logs of the Federal Highway Administration and AASHTO, and Wikipedia articles, read in December 2026. Each road’s History page names its sources.", "https://en.wikipedia.org/wiki/Interstate_Highway_System")
                    item("Hills and mountains", "Terrain Tiles on AWS. United States 3DEP and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey. ETOPO1: U.S. National Oceanic and Atmospheric Administration. Canada: contains information under the Open Government Licence, Canada. Mexico: INEGI, Continental relief, 2016.", "https://registry.opendata.aws/terrain-tiles/")
                    item("Coasts, lakes and country shapes", "Natural Earth, public domain, and Overture Maps.", "https://www.naturalearthdata.com")
                    item("Small streets when you zoom in", "OpenFreeMap, © OpenMapTiles, data from OpenStreetMap.", "https://openfreemap.org")
                    item("Satellite pictures", "Map services and data available from U.S. Geological Survey, National Geospatial Program.", "https://www.usgs.gov/programs/national-geospatial-program/national-map")
                    item("The map engine", "MapLibre Native, BSD license.", "https://maplibre.org")
                    item("The lettering", "Overpass, by Delve Withrington and others, SIL Open Font License. Changed slightly for Mileway.", "https://overpassfont.org")
                    item("The shapes of the signs", "OpenStreetMap Americana, given to the public domain.", "https://github.com/osm-americana/openstreetmap-americana")
                    Button { showsTexts = true } label: { HStack { Text("Licenses, word for word").font(.strong); Spacer(); Icon(.next, size: 18).foregroundStyle(Look.quiet) }.foregroundStyle(Look.ink).frame(minHeight: 54) }.buttonStyle(QuietPress())
                    Text("Mileway is not made by a highway department. Roads change, so go by the signs you see, not by the app, and never look at it while you drive.").font(.reading).foregroundStyle(Look.quiet).lineSpacing(3).padding(.top, 22)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 40)
            }
        }
        .page()
        .sheet(isPresented: $showsTexts) { LicensesPage() }
    }
    private func item(_ name: String, _ text: String, _ url: String) -> some View {
        VStack(spacing: 0) {
            Button { if let u = URL(string: url) { openURL(u) } } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) { Text(name).font(.strong); Text(text).font(.sign(15.5, .regular)).foregroundStyle(Look.quiet).lineSpacing(2) }.multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Look.quiet).padding(.top, 4)
                }
                .foregroundStyle(Look.ink).padding(.vertical, 13)
            }
            .buttonStyle(QuietPress())
            Rule()
        }
    }
}

/// The license texts that have to come with the app.
private struct LicensesPage: View {
    private static let texts = Bundle.main.url(forResource: "Licenses", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }?.components(separatedBy: "\n\n") ?? []
    var body: some View {
        VStack(spacing: 0) {
            SheetTop("Licenses")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) { ForEach(Self.texts.indices, id: \.self) { Text(Self.texts[$0]).font(.small) } }.padding(.horizontal, Look.side).padding(.vertical, 16)
            }
        }
        .page()
    }
}

/// Goes straight to a screen when the app is started by a test or by the script that takes pictures.
@MainActor enum Opener {
    static func run(_ app: AppModel) {
        guard let what = Launch.open else { return }
        let part = Launch.part ?? ""
        func go(_ tab: AppTab, _ page: Page? = nil) { app.tab = tab; if let page { app.paths[tab] = [page] } }
        func town(_ name: String) -> Atlas.TownEntry? { app.search.towns(name.replacingOccurrences(of: "_", with: " "), limit: 1).first }
        switch what {
        case "search": app.isSearching = true
        case "road":
            let p = part.split(separator: "/").map(String.init)
            go(.atlas, .road(p.first ?? "I-70", p.count > 1 ? RoadPart(rawValue: p[1]) ?? .overview : .overview))
        case "follow": app.follow = FollowRequest(road: part.isEmpty ? "I-70" : part)
        case "poster": app.poster = app.road(part.isEmpty ? "I-70" : part)
        case "discover": go(.discover)
        case "state": go(.discover, .state(part))
        case "states": go(.discover, .states)
        case "city": go(.discover, .city(part))
        case "cities": go(.discover, .cities)
        case "town": if let t = town(part) { go(.discover, .town(t)) }
        case "kind": go(.discover, .kind(RoadKind(rawValue: part) ?? .main))
        case "collections": go(.discover, .collections)
        case "collection": go(.discover, .collection(part))
        case "rankings": go(.discover, .rankings(.main, Ranking(rawValue: part) ?? .longest))
        case "lessons": go(.discover, .lessons)
        case "lesson": go(.discover, .lesson(part))
        case "signs": go(.discover, .signs)
        case "time": go(.discover, .timeMachine)
        case "ways":
            let p = part.split(separator: "/").map(String.init)
            if p.count == 2, let a = town(p[0]), let b = town(p[1]) { go(.atlas, .ways(a, b)) }
        case "crossing": go(.atlas, .crossing(String(part.prefix(2)), String(part.suffix(2))))
        case "compare": app.comparing = part.isEmpty ? [] : part.split(separator: "/").map(String.init); go(.compare)
        case "pick": go(.compare)
        case "saved": go(.saved)
        case "passport": go(.saved, .passport)
        case "list": if let l = app.keep.all.lists.first { go(.saved, .list(l.id)) }
        default: break
        }
    }
}
