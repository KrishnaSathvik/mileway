import MilewayKit
import SwiftUI

@main
struct MilewayApp: App {
    @State private var app: AppModel

    init() {
        #if DEBUG
        if Launch.resets {
            for key in ["units", "look", "mapLook", "mapKinds", "mapTolls"] { UserDefaults.standard.removeObject(forKey: key) }
        }
        #endif
        ReliefTiles.connect()
        _app = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(Settings.shared.look.scheme)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @State private var opened: Set<AppTab> = [.atlas]

    /// Nobody has pressed Start on this phone yet.
    private var isNew: Bool { Settings.shared.startedOn == nil }

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            ZStack {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    if opened.contains(tab) || app.tab == tab {
                        NavigationStack(path: Binding(get: { app.paths[tab] ?? [] }, set: { app.paths[tab] = $0 })) {
                            home(tab)
                                .toolbar(.hidden, for: .navigationBar)
                                .navigationDestination(for: Page.self) { PageView(page: $0) }
                        }
                        .opacity(app.tab == tab ? 1 : 0)
                        .allowsHitTesting(app.tab == tab)
                        .accessibilityHidden(app.tab != tab)
                    }
                }
            }
            if !app.hidesTabs { TabStrip() }
        }
        .ignoresSafeArea(.keyboard)
        .background(Look.paper.ignoresSafeArea())
        .onChange(of: app.tab) { _, tab in opened.insert(tab) }
        .fullScreenCover(item: $app.follow) { FollowScreen(request: $0) }
        .sheet(item: $app.poster) { PosterScreen(road: $0) }
        .fullScreenCover(isPresented: $app.isSearching) { SearchScreen() }
        .accessibilityHidden(isNew)
        .overlay { if isNew { WelcomeScreen { withAnimation(.easeOut(duration: 0.3)) { Settings.shared.startedOn = .now } }.transition(.opacity) } }
        .task { Opener.run(app); await Launch.goDown() }
    }

    @ViewBuilder private func home(_ tab: AppTab) -> some View {
        switch tab {
        case .atlas: AtlasScreen()
        case .discover: DiscoverScreen()
        case .compare: CompareScreen(ids: [])
        case .saved: SavedScreen()
        }
    }
}

/// The four parts of the app.
struct TabStrip: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button {
                    if app.tab == tab { app.paths[tab] = [] } else { app.tab = tab }
                } label: {
                    VStack(spacing: 4) {
                        Icon(tab.glyph, size: 24, isFilled: false)
                        Text(tab.title).font(.fixedSign(11.5, app.tab == tab ? .heavy : .semibold))
                    }
                    .foregroundStyle(app.tab == tab ? Look.greenText : Look.quiet)
                    .frame(maxWidth: .infinity).padding(.top, 9).padding(.bottom, 4)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(app.tab == tab ? .isSelected : [])
                .accessibilityIdentifier("tab-" + tab.rawValue)
            }
        }
        .background(Look.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rule() }
    }
}
