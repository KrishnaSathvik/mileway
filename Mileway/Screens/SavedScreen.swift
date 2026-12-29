import MilewayKit
import SwiftUI

/// Everything the person keeps.
struct SavedScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isNaming = false
    @State private var name = ""
    @State private var showsSettings = false

    var body: some View {
        let k = app.keep.all
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Saved").font(.pageTitle).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { showsSettings = true } label: { Icon(.settings).frame(width: 44, height: 44) }.foregroundStyle(Look.ink).accessibilityLabel("Settings").accessibilityIdentifier("settings")
                }
                .padding(.horizontal, Look.side).padding(.top, 6)
                Button { app.open(.passport) } label: { PassportStrip() }.buttonStyle(QuietPress()).padding(.horizontal, 12).padding(.top, 10).accessibilityIdentifier("passport")

                let roads = k.items.filter { $0.kind == .road }.compactMap { app.road($0.ref) }
                if k.items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Heading("Nothing saved yet")
                        HStack(alignment: .top, spacing: 14) {
                            Icon(.saved, size: 28).foregroundStyle(Look.greenText)
                            Text("Tap this mark on any road, state, city or sight, and you’ll find it here.").font(.reading).lineSpacing(3)
                        }
                        Button("Look at the map") { app.tab = .atlas }.buttonStyle(MainButton()).padding(.top, 12)
                    }
                    .padding(.horizontal, Look.side).padding(.top, 34)
                }
                if !roads.isEmpty { section("Roads", roads.count); RoadList(roads: roads) }
                let states = k.items.filter { $0.kind == .state }
                if !states.isEmpty {
                    section("States", states.count)
                    ForEach(states) { s in
                        row { Sketch(lines: [], states: [s.ref]).landColors(Look.greenText, Look.greenText).frame(width: 50, height: 40) } title: { States.name(s.ref) } under: { Words.count(app.atlas.roads(in: s.ref).count, "road") } open: { app.open(.state(s.ref)) }
                    }
                }
                let cities = k.items.filter { $0.kind == .city }.compactMap { app.content.city($0.ref) }
                if !cities.isEmpty {
                    section("Cities", cities.count)
                    ScrollView(.horizontal) { HStack(spacing: 12) { ForEach(cities) { c in Button { app.open(.city(c.id)) } label: { CityTile(city: c) }.buttonStyle(QuietPress()) } }.padding(.horizontal, Look.side) }.scrollIndicators(.hidden).padding(.top, 8)
                }
                let sights = k.items.filter { $0.kind == .sight }
                if !sights.isEmpty {
                    section("Sights", sights.count)
                    ForEach(sights) { s in
                        let r = s.road.flatMap(app.road)
                        row { if let r { SignView(r, height: r.sign.family == "name" ? 22 : 36).frame(width: 50) } } title: { s.ref } under: { r.map { "On \($0.short), \(Settings.shared.units.text((s.mile ?? 0).rounded())) from its start" } ?? "" } open: { if let r { app.open(.road(r.id, .sights)) } }
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    Heading("Your lists")
                    Button("New list") { name = ""; isNaming = true }.font(.sign(15.5, .bold)).foregroundStyle(Look.greenText).fixedSize().accessibilityIdentifier("new-list")
                }
                .padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 4)
                if k.lists.isEmpty { Text("Make a list for a trip, or of the roads you want to drive one day.").font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 4) }
                ForEach(k.lists) { l in
                    let mine = ListPage.roads(l, app)
                    row { Sketch(mine, color: Look.greenText, width: 1.6).frame(width: 60, height: 42) } title: { l.name } under: { Words.count(mine.count, "road") } open: { app.open(.list(l.id)) }
                }

                let recent = k.recent.compactMap(app.road)
                if !recent.isEmpty {
                    Heading("Looked at lately").padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 10)
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(recent) { r in
                                Button { app.open(.road(r.id)) } label: { VStack(spacing: 6) { SignView(r, height: r.sign.family == "name" ? 22 : 42).frame(height: 42); Text(r.short).font(.small).foregroundStyle(Look.quiet).lineLimit(1) }.frame(minWidth: 62, maxWidth: 130) }.buttonStyle(QuietPress())
                            }
                        }
                        .padding(.horizontal, Look.side)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .padding(.bottom, 40)
        }
        .page()
        .alert("New list", isPresented: $isNaming) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Make it") {
                let l = Keepsakes.List(name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "My roads" : name.trimmingCharacters(in: .whitespaces))
                app.keep.change { $0.lists.insert(l, at: 0) }
                app.open(.list(l.id))
            }
        } message: { Text("What is it for? “Summer trip”, for example.") }
        .sheet(isPresented: $showsSettings) { SettingsScreen() }
    }

    private func section(_ title: String, _ n: Int) -> some View {
        HStack(alignment: .firstTextBaseline) { Heading(title); Text("\(n)").font(.strong).foregroundStyle(Look.quiet) }.padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 4)
    }

    private func row<V: View>(@ViewBuilder _ front: () -> V, title: () -> String, under: () -> String, open: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 14) {
                    front()
                    VStack(alignment: .leading, spacing: 2) { Text(title()).font(.strong); Text(under()).font(.small).foregroundStyle(Look.quiet) }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Icon(.next, size: 18).foregroundStyle(Look.quiet)
                }
                .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 10)
            }
            .buttonStyle(QuietPress())
            Rule().padding(.leading, 84)
        }
    }
}

/// The passport in short, on asphalt.
private struct PassportStrip: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let k = app.keep.all, driven = k.drivenRoads.compactMap(app.road), seen = k.exploredRoads.compactMap(app.road)
        VStack(alignment: .leading, spacing: 14) {
            HStack { Text("Road passport").font(.sign(20, .heavy, relativeTo: .title3)); Spacer(); Icon(.next, size: 18).opacity(0.7) }
            if driven.isEmpty && seen.isEmpty {
                Text("Collect the signs of the roads you explore here and the ones you drive for real.").font(.sign(16, .regular)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 28) {
                    figure(driven.count, "driven"); figure(seen.count, "explored")
                    Spacer(minLength: 0)
                }
                HStack(spacing: 9) { ForEach((driven + seen.filter { !driven.contains($0) }).filter { $0.sign.family != "name" }.prefix(7)) { SignView($0, height: 34) } }
            }
        }
        .foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.asphalt, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
    private func figure(_ n: Int, _ word: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) { Text("\(n)").font(.sign(34, .heavy, relativeTo: .largeTitle)); Text(word).font(.sign(17, .medium)).lineLimit(1).minimumScaleFactor(0.6) }
    }
}

// MARK: Lists

struct ListPage: View {
    let id: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var isAdding = false
    @State private var isNaming = false
    @State private var isDeleting = false
    @State private var isEditing = false
    @State private var name = ""

    static func roads(_ l: Keepsakes.List, _ app: AppModel) -> [Road] { l.items.filter { $0.hasPrefix("road:") }.compactMap { app.road(String($0.dropFirst(5))) } }

    var body: some View {
        let u = Settings.shared.units
        if let list = app.keep.all.lists.first(where: { $0.id == id }) {
            let roads = Self.roads(list, app)
            VStack(spacing: 0) {
                PageBar(list.name) {
                    Menu {
                        if !roads.isEmpty { Button(isEditing ? "Done" : "Remove roads", systemImage: "minus.circle") { withAnimation { isEditing.toggle() } } }
                        Button("Change the name", systemImage: "pencil") { name = list.name; isNaming = true }
                        Button("Delete this list", systemImage: "trash", role: .destructive) { isDeleting = true }
                    } label: { Image(systemName: "ellipsis").font(.system(size: 20, weight: .bold)).frame(width: 44, height: 44) }.accessibilityLabel("More").accessibilityIdentifier("list-more")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if roads.isEmpty {
                            Text("This list is empty").font(.lead).padding(.horizontal, Look.side).padding(.top, 24)
                            Text("Add the roads you want to keep together.").font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 4)
                        } else {
                            Sketch(roads, color: Look.greenText, width: 3).aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 10).padding(.top, 8)
                            Text("\(Words.count(roads.count, "road")), \(u.text(roads.reduce(0) { $0 + $1.miles })) in all").font(.lead).padding(.horizontal, Look.side).padding(.top, 14).padding(.bottom, 8)
                            ForEach(roads) { r in
                                HStack(spacing: 0) {
                                    Button { app.open(.road(r.id)) } label: { RoadRow(road: r, figure: isEditing ? nil : u.text(r.miles), showsArrow: !isEditing) }.buttonStyle(QuietPress())
                                    if isEditing { Button("Remove") { withAnimation(.snappy) { change { $0.items.removeAll { $0 == "road:" + r.id } } } }.font(.sign(15.5, .bold)).foregroundStyle(Look.greenText).frame(minHeight: 44).padding(.trailing, Look.side).accessibilityLabel("Remove \(r.title)") }
                                }
                                Rule().padding(.leading, 84)
                            }
                        }
                        Button("Add roads") { isAdding = true }.buttonStyle(MainButton()).padding(Look.side).accessibilityIdentifier("add-roads")
                        if isEditing { Button("Done") { withAnimation { isEditing = false } }.buttonStyle(SecondButton()).padding(.horizontal, Look.side) }
                    }
                    .padding(.bottom, 30)
                }
            }
            .page()
            .sheet(isPresented: $isAdding) { RoadPicker(title: "Add to \(list.name)", taken: roads.map(\.id), staysOpen: true) { r in change { $0.items.append("road:" + r.id) } } }
            .alert("Change the name", isPresented: $isNaming) {
                TextField("Name", text: $name)
                Button("Cancel", role: .cancel) {}
                Button("Save") { let n = name.trimmingCharacters(in: .whitespaces); if !n.isEmpty { change { $0.name = n } } }
            }
            .confirmationDialog("Delete “\(list.name)”?", isPresented: $isDeleting, titleVisibility: .visible) {
                Button("Delete list", role: .destructive) { dismiss(); app.keep.change { $0.lists.removeAll { $0.id == id } } }
            } message: { Text("The roads stay in the app. Only the list goes away.") }
        } else {
            VStack { PageBar("List"); Text("This list was deleted.").font(.reading); Spacer() }.page()
        }
    }

    private func change(_ edit: (inout Keepsakes.List) -> Void) {
        app.keep.change { k in if let i = k.lists.firstIndex(where: { $0.id == id }) { edit(&k.lists[i]) } }
    }
}

// MARK: Passport

/// The signs of the roads a person has explored in the app and driven for real. The two are never mixed.
struct PassportPage: View {
    @Environment(AppModel.self) private var app
    @State private var showsDriven = true
    @State private var isMarking = false
    @State private var kind = RoadKind.main

    var body: some View {
        let k = app.keep.all, u = Settings.shared.units
        let set = Set(showsDriven ? k.drivenRoads : k.exploredRoads)
        let mine = app.atlas.roads.filter { set.contains($0.id) }
        let all = app.atlas.roads.filter { $0.kind == kind }.sorted { ($0.digits ?? 9999, $0.id) < ($1.digits ?? 9999, $1.id) }
        VStack(spacing: 0) {
            PageBar("Road passport") { if isMarking { Button("Done") { withAnimation(.snappy) { isMarking = false } }.font(.sign(18, .bold)).foregroundStyle(Look.greenText).frame(minHeight: 44).accessibilityIdentifier("done-marking") } }
            Choice(options: [(true, "Driven"), (false, "Explored")], value: $showsDriven, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.horizontal, Look.side).padding(.top, 4)
                .onChange(of: showsDriven) { isMarking = false }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        Text("\(mine.count)").font(.sign(62, .heavy, relativeTo: .largeTitle)).foregroundStyle(Look.greenText).contentTransition(.numericText())
                        Text(showsDriven ? (mine.count == 1 ? "road driven" : "roads driven") : (mine.count == 1 ? "road explored" : "roads explored")).font(.sign(22, .bold, relativeTo: .title2))
                    }
                    Text(showsDriven ? "Roads you have been on in real life. You mark them yourself, and one trip on a part of the road is enough." : "Roads you have opened or followed here in the app.").font(.reading).foregroundStyle(Look.quiet).lineSpacing(3)
                    // While marking, the signs come right to the top.
                    if !mine.isEmpty, !isMarking {
                        let states = Set(mine.flatMap(\.states))
                        Sketch(mine, color: Look.greenText, width: 2.6).aspectRatio(1.55, contentMode: .fit).padding(.top, 14)
                        VStack(spacing: 0) {
                            Fact("Interstates", "\(mine.filter { $0.kind == .main }.count) of \(app.atlas.roads.filter { $0.kind == .main }.count)")
                            Fact("States they pass through", "\(states.count)")
                            if let long = mine.max(by: { $0.miles < $1.miles }) { Fact("Longest of them", "\(long.short), \(u.text(long.miles))") }
                            if let high = mine.max(by: { $0.highestFeet < $1.highestFeet }) { Fact("Highest of them", "\(high.short), \(u.up(high.topFeet))") }
                        }
                        .padding(.top, 8)
                    }
                    if showsDriven {
                        // The way out of marking is "Done" at the top, where it stays while the signs scroll.
                        if isMarking { Text("Tap every sign you have driven under.").font(.strong).padding(.top, 16) } else {
                            Button("Mark roads you’ve driven") { withAnimation(.snappy) { isMarking = true } }.buttonStyle(MainButton()).padding(.top, 20).accessibilityIdentifier("mark-driven")
                        }
                    }
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach([RoadKind.main, .city, .us, .toll, .scenic], id: \.self) { x in
                                Button { withAnimation(.snappy) { kind = x } } label: { Text(x.plural).font(.sign(14.5, .bold)).foregroundStyle(x == kind ? .white : Look.ink).padding(.horizontal, 13).frame(minHeight: 40).background(x == kind ? Look.asphalt : Look.tint, in: .rect(cornerRadius: 8)) }.buttonStyle(.plain).accessibilityAddTraits(x == kind ? .isSelected : [])
                            }
                        }
                        .padding(.horizontal, Look.side)
                    }
                    .scrollIndicators(.hidden).padding(.horizontal, -Look.side).padding(.top, 24)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: all.first?.sign.family == "name" || kind == .scenic ? 150 : 62), spacing: 6)], spacing: 12) {
                        ForEach(all) { r in stamp(r, isOn: set.contains(r.id)) }
                    }
                    .padding(.top, 18)
                }
                .padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 40).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .page()
        .onAppear { if Launch.at == "explored" { showsDriven = false }; if Launch.at == "mark" { isMarking = true } }
    }

    private func stamp(_ r: Road, isOn: Bool) -> some View {
        Button {
            if isMarking { app.keep.change { $0.setDriven(r.id, !isOn) } } else { app.open(.road(r.id)) }
        } label: {
            VStack(spacing: 4) {
                SignView(r, height: r.sign.family == "name" ? 27 : 46)
                    .saturation(isOn ? 1 : 0).opacity(isOn ? 1 : 0.28)
                    .overlay(alignment: .bottomTrailing) { if isOn, showsDriven { Icon(.check, size: 12).foregroundStyle(.white).padding(3).background(Look.green, in: .circle).overlay { Circle().strokeBorder(Look.paper, lineWidth: 1.5) }.offset(x: 6, y: 4) } }
                if let p = r.place, kind == .city { Text(p.name).font(.fixedSign(10.5, .semibold)).foregroundStyle(Look.quiet).lineLimit(1).minimumScaleFactor(0.7) }
            }
            .frame(minHeight: 58)
        }
        .buttonStyle(QuietPress())
        .sensoryFeedback(.success, trigger: isOn) { _, new in new && isMarking }
        .accessibilityLabel(r.title + (kind == .city ? ", \(r.place?.name ?? "")" : "")).accessibilityValue(isOn ? (showsDriven ? "Driven" : "Explored") : "Not yet").accessibilityIdentifier("stamp-" + r.id)
    }
}
