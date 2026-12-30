import MilewayKit
import SwiftUI

/// Search for a road, a city or a state from anywhere in the app.
struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isTyping: Bool

    private var hits: [Search.Hit] { app.search.hits(text, near: app.here.at) }

    var body: some View {
        VStack(spacing: 0) {
            field
            Rule()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if text.trimmingCharacters(in: .whitespaces).isEmpty { ideas }
                    else {
                        let found = hits
                        if found.isEmpty { nothing } else {
                            if let note = note(for: found) { Text(note).font(.small).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 16).padding(.bottom, 4) }
                            ForEach(found) { hit in HitRow(hit: hit) { open(hit) }; Rule().padding(.leading, 84) }
                        }
                    }
                }
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .page()
        .onAppear {
            isTyping = !Launch.isExample
            if Launch.open == "search", let t = Launch.part { text = t.replacingOccurrences(of: "_", with: " "); isTyping = false }
        }
    }

    private var field: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: { Icon(.back).frame(width: 44, height: 44) }.accessibilityLabel("Back").accessibilityIdentifier("close-search")
            TextField("", text: $text, prompt: Text("70, Route 66 or Denver").foregroundStyle(Look.quiet))
                .font(.sign(18, .semibold)).focused($isTyping).submitLabel(.search).autocorrectionDisabled().textInputAutocapitalization(.words)
                .onSubmit { app.keep.change { $0.searched(text) } }
                .accessibilityLabel("Search").accessibilityIdentifier("search-field")
            if !text.isEmpty { Button { text = ""; isTyping = true } label: { Icon(.close, size: 18).frame(width: 44, height: 44) }.accessibilityLabel("Clear") }
        }
        .foregroundStyle(Look.ink)
        .padding(.horizontal, 8).frame(minHeight: 56)
    }

    /// Several roads can wear the same number, which is what confuses people most.
    private func note(for found: [Search.Hit]) -> String? {
        let same = found.compactMap { if case .road(let r) = $0, r.digits != nil, r.number.filter(\.isNumber) == text.filter(\.isNumber) || r.id == "e470" && text.contains("470") { r } else { nil } }
        guard text.contains(where: \.isNumber), same.count > 1 else { return nil }
        return "\(same.count) roads use this number. The place under each name tells them apart."
    }

    @ViewBuilder private var ideas: some View {
        if !app.keep.all.searches.isEmpty {
            Heading("Recent searches").padding(.horizontal, Look.side).padding(.top, 24).padding(.bottom, 6)
            ForEach(app.keep.all.searches, id: \.self) { s in
                Button { text = s; isTyping = false } label: {
                    HStack(spacing: 14) { Icon(.clock, size: 20).foregroundStyle(Look.quiet); Text(s).font(.reading); Spacer() }.padding(.horizontal, Look.side).frame(minHeight: 48)
                }.buttonStyle(QuietPress())
            }
        }
        Heading("Try these").padding(.horizontal, Look.side).padding(.top, 24).padding(.bottom, 6)
        ForEach([("470", "Five roads, one number"), ("Denver", "A city and all its highways"), ("Chicago to St. Louis", "The ways between two cities"), ("Colorado and Kansas", "Roads that cross both states"), ("Pacific Coast Highway", "A road by its name")], id: \.0) { idea in
            Button { text = idea.0; isTyping = false } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(idea.0).font(.strong)
                        Text(idea.1).font(.small).foregroundStyle(Look.quiet)
                    }
                    Spacer()
                    Icon(.next, size: 18).foregroundStyle(Look.quiet)
                }
                .padding(.horizontal, Look.side).frame(minHeight: 62)
            }
            .buttonStyle(QuietPress())
            Rule().padding(.leading, Look.side)
        }
    }

    private var nothing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nothing found for “\(text)”").font(.lead)
            Text("Try a road number such as 70, a name such as Route 66, a city, or two cities such as Chicago to St. Louis.").font(.reading).foregroundStyle(Look.quiet)
        }
        .padding(Look.side).padding(.top, 12)
    }

    private func open(_ hit: Search.Hit) {
        app.keep.change { $0.searched(text) }
        dismiss()
        switch hit {
        case .road(let r): app.open(.road(r.id))
        case .town(let t): app.open(app.content.cities.first { $0.name == t.name && $0.state == t.state }.map { .city($0.id) } ?? .town(t))
        case .state(let s): app.open(.state(s))
        case .between(let a, let b): app.open(.ways(a, b))
        case .crossing(let a, let b): app.open(.crossing(a, b))
        }
    }
}

struct HitRow: View {
    let hit: Search.Hit
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            switch hit {
            case .road(let r): RoadRow(road: r)
            case .town(let t): row("City", t.name, t.people > 0 ? "\(States.name(t.state)), \(Words.people(t.people)) people" : States.name(t.state))
            case .state(let s): row(s, States.name(s), "All its highways")
            case .between(let a, let b): row("Ways", "\(a.name) to \(b.name)", "Highways that link them")
            case .crossing(let a, let b): row("Both", "\(States.name(a)) and \(States.name(b))", "Roads that cross both")
            }
        }
        .buttonStyle(QuietPress())
    }

    private func row(_ tag: String, _ title: String, _ under: String) -> some View {
        HStack(spacing: 14) {
            Text(tag).font(.fixedSign(12.5, .heavy)).foregroundStyle(.white).frame(width: 46, height: 30).background(Look.asphalt, in: .rect(cornerRadius: 6)).frame(width: 50)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.strong).foregroundStyle(Look.ink)
                Text(under).font(.small).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
            Icon(.next, size: 18).foregroundStyle(Look.quiet)
        }
        .padding(.horizontal, Look.side).padding(.vertical, 12)
    }
}

/// One road in a list: its sign, its name and where it is.
struct RoadRow: View {
    let road: Road
    /// Replaces the line under the name.
    var note: String?
    /// A figure on the right, such as a length.
    var figure: String?
    var showsArrow = true
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        HStack(spacing: 14) {
            SignView(road, height: road.sign.family == "name" ? 24 : 38)
                .scaleEffect(min(1, 50 / (CGFloat(road.sign.family == "name" ? 24 : 38) * SignArt.shape(road.sign)))).frame(width: 50, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(road.title).font(.strong).foregroundStyle(Look.ink)
                Text(note ?? road.whereabouts).font(.small).foregroundStyle(Look.quiet).multilineTextAlignment(.leading)
                if let figure, size.isAccessibilitySize { Text(figure).font(.strong).foregroundStyle(Look.ink) }
            }
            Spacer(minLength: 0)
            if let figure, !size.isAccessibilitySize { Text(figure).font(.strong).foregroundStyle(Look.ink).multilineTextAlignment(.trailing) }
            if showsArrow { Icon(.next, size: 18).foregroundStyle(Look.quiet) }
        }
        .padding(.horizontal, Look.side).padding(.vertical, 11)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
