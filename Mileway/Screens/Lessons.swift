import MilewayKit
import SwiftUI

/// Short lessons about road numbers and road words. Each has something to try.
enum Lesson: String, CaseIterable, Identifiable {
    case even, grow, three, same, split, missing, exits, kinds, words, shared, names, rules
    var id: String { rawValue }
    var title: String {
        switch self {
        case .even: "Odd or even"
        case .grow: "Numbers grow across the map"
        case .three: "Three numbers"
        case .same: "One number, many cities"
        case .split: "A road that splits in two"
        case .missing: "Why there is no I-50"
        case .exits: "What exit numbers tell you"
        case .kinds: "Who numbers the roads"
        case .words: "Freeway, turnpike, beltway"
        case .shared: "Two roads in one"
        case .names: "One road, many names"
        case .rules: "Roads that break the rules"
        }
    }
    var under: String {
        switch self {
        case .even: "Which way the road runs"
        case .grow: "Where in the country you are"
        case .three: "Around the city or into it"
        case .same: "Why there are so many 295s"
        case .split: "I-35E and I-35W"
        case .missing: "And no I-60 either"
        case .exits: "Count the miles without a map"
        case .kinds: "Interstate, US highway, state highway"
        case .words: "What people mean by them"
        case .shared: "When signs come in pairs"
        case .names: "Why locals never use the number"
        case .rules: "A few that go their own way"
        }
    }
    /// The road whose sign stands for the lesson.
    var sign: String {
        switch self {
        case .even: "I-70"
        case .grow: "I-95"
        case .three: "I-435"
        case .same: "I-295-FL"
        case .split: "I-35E-MN"
        case .missing: "US-50"
        case .exits: "I-25"
        case .kinds: "US-1"
        case .words: "I-495-MD"
        case .shared: "I-94"
        case .names: "I-90"
        case .rules: "US-101"
        }
    }
    var next: Lesson? { Self.allCases.firstIndex(of: self).flatMap { $0 + 1 < Self.allCases.count ? Self.allCases[$0 + 1] : nil } }
}

struct LessonsPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 0) {
            PageBar("How road numbers work")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    NumberReader().padding(.horizontal, 12).padding(.top, 10)
                    Heading("Short lessons").padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 6)
                    ForEach(Lesson.allCases) { l in
                        Button { app.open(.lesson(l.id)) } label: {
                            HStack(spacing: 14) {
                                if let r = app.road(l.sign) { SignView(r, height: 38).frame(width: 50) }
                                VStack(alignment: .leading, spacing: 2) { Text(l.title).font(.strong); Text(l.under).font(.small).foregroundStyle(Look.quiet) }.multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Icon(.next, size: 18).foregroundStyle(Look.quiet)
                            }
                            .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 12)
                        }
                        .buttonStyle(QuietPress()).accessibilityIdentifier("lesson-" + l.id)
                        Rule().padding(.leading, 84)
                    }
                }
                .padding(.bottom, 36)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .page()
    }
}

/// Type a number and see what it says.
private struct NumberReader: View {
    @Environment(AppModel.self) private var app
    @State private var isInterstate = true
    @State private var text = "270"
    @FocusState private var isTyping: Bool

    private var roads: [Road] { app.atlas.roads.filter { $0.number == text && (isInterstate ? $0.kind.isInterstate : $0.kind == .us) } }

    var body: some View {
        let found = roads
        VStack(alignment: .leading, spacing: 0) {
            Text("What does the number say?").font(.sign(20, .heavy, relativeTo: .title3))
            HStack(spacing: 16) {
                SignView(RoadSign(family: isInterstate ? "i" : "us", text: text.isEmpty ? "?" : text), height: 84)
                VStack(alignment: .leading, spacing: 10) {
                    TextField("", text: $text, prompt: Text("Number").foregroundStyle(.white.opacity(0.6)))
                        .keyboardType(.numberPad).focused($isTyping).font(.sign(30, .heavy, relativeTo: .title)).foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(minHeight: 50)
                        .overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.white.opacity(0.7), lineWidth: 2) }
                        .onChange(of: text) { _, t in let d = String(t.filter(\.isNumber).drop { $0 == "0" }.prefix(3)); if d != t { text = d } }
                        .accessibilityLabel("Road number").accessibilityIdentifier("number-field")
                    HStack(spacing: 8) { family("Interstate", true); family("US highway", false) }
                }
            }
            .padding(.vertical, 16)
            if let r = found.first {
                ForEach(Numbers.clues(for: r, parent: r.parent.flatMap(app.road))) { c in clue(c.part, c.says) }
                if found.count > 1 { Text("\(found.count) roads have this number: \(Words.list(Array(found.compactMap { $0.place?.name ?? $0.start?.name }.prefix(4))))\(found.count > 4 ? " and more" : "").").font(.sign(16, .regular)).padding(.top, 8) }
                Button(found.count > 1 ? "Open \(r.short) in \(r.place?.name ?? r.stateNames)" : "Open \(r.short)") { isTyping = false; app.open(.road(r.id)) }.buttonStyle(MainButton()).padding(.top, 14)
            } else if text.isEmpty {
                Text("Type a number from a road sign.").font(.reading)
            } else {
                Text(isInterstate ? "There is no Interstate \(text)." : "There is no US highway \(text).").font(.reading)
            }
        }
        .foregroundStyle(.white).padding(16)
        .background(Look.asphalt, in: .rect(cornerRadius: 14))
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { isTyping = false } } }
    }

    private func family(_ name: String, _ v: Bool) -> some View {
        Button { isInterstate = v } label: {
            Text(name).font(.sign(14, .bold, relativeTo: .subheadline)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(isInterstate == v ? Color(hex: 0x17191A) : .white)
                .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 38).background(isInterstate == v ? .white : .clear, in: .rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.6), lineWidth: 1.5) }
        }
        .buttonStyle(.plain).accessibilityAddTraits(isInterstate == v ? .isSelected : [])
    }
    private func clue(_ part: String, _ says: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(part).font(.fixedSign(17, .heavy)).foregroundStyle(Color(hex: 0x17191A)).padding(.horizontal, 8).frame(minWidth: 46, minHeight: 32).background(.white, in: .rect(cornerRadius: 6))
            Text(says).font(.sign(16.5, .regular)).padding(.top, 5)
        }
        .padding(.vertical, 6).accessibilityElement(children: .combine)
    }
}

struct LessonPage: View {
    let id: String
    @Environment(AppModel.self) private var app

    var body: some View {
        let lesson = Lesson(rawValue: id) ?? .even
        VStack(spacing: 0) {
            PageBar(lesson.title)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch lesson {
                    case .even: EvenLesson()
                    case .grow: GrowLesson()
                    case .three: ThreeLesson()
                    case .same: SameLesson()
                    case .split: SplitLesson()
                    case .missing: MissingLesson()
                    case .exits: ExitLesson()
                    case .kinds: KindsLesson()
                    case .words: WordsLesson()
                    case .shared: SharedLesson()
                    case .names: NamesLesson()
                    case .rules: RulesLesson()
                    }
                    if let next = lesson.next {
                        Button("Next: \(next.title)") { app.paths[app.tab, default: []].removeLast(); app.open(.lesson(next.id)) }.buttonStyle(MainButton()).padding(.horizontal, Look.side).padding(.top, 34).accessibilityIdentifier("next-lesson")
                    }
                }
                .padding(.bottom, 40)
            }
        }
        .page()
    }
}

// MARK: Pieces

private struct Say: View {
    let text: String
    var isLead = false
    init(_ text: String, lead: Bool = false) { self.text = text; isLead = lead }
    var body: some View { Text(text).font(isLead ? .lead : .reading).lineSpacing(isLead ? 3 : 4).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 14) }
}

private struct Examples: View {
    let title: String
    let ids: [String]
    var note: ((Road) -> String?)?
    @Environment(AppModel.self) private var app
    init(_ title: String, _ ids: [String], note: ((Road) -> String?)? = nil) { (self.title, self.ids, self.note) = (title, ids, note) }
    var body: some View {
        Heading(title).padding(.horizontal, Look.side).padding(.top, 32).padding(.bottom, 4)
        RoadList(roads: ids.compactMap(app.road), note: note)
    }
}

/// The country with some roads in green and the rest pale.
private struct LitMap: View {
    let lit: [Road]
    var pale: [Road] = []
    var width: CGFloat = 3
    var body: some View {
        Sketch(lines: pale.map { .init(id: $0.id, points: $0.outline, color: Look.bar, width: 1.6) } + lit.map { .init(id: $0.id, points: $0.outline, color: Look.greenText, width: width) })
            .aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 10)
    }
}

/// A sign that sits where a road is, on top of a drawing of the country.
private struct SignsOnMap: View {
    let spots: [(sign: RoadSign, at: Coordinate)]
    var height: CGFloat = 26
    var body: some View {
        GeometryReader { g in
            ForEach(spots.indices, id: \.self) { i in SignView(spots[i].sign, height: height).position(Self.place(spots[i].at, in: g.size)) }
        }
        .aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 10).accessibilityHidden(true)
    }
    static func place(_ c: Coordinate, in size: CGSize) -> CGPoint {
        let b = [-124.8, 24.4, -66.9, 49.4], k = cos((b[1] + b[3]) / 2 * .pi / 180), w = (b[2] - b[0]) * k, h = b[3] - b[1]
        let s = min((size.width - 8) / w, (size.height - 8) / h), ox = (size.width - w * s) / 2, oy = (size.height - h * s) / 2
        return CGPoint(x: ox + (c.lon - b[0]) * k * s, y: oy + (b[3] - c.lat) * s)
    }
}

// MARK: Lessons

private struct EvenLesson: View {
    @Environment(AppModel.self) private var app
    @State private var isEven = true
    var body: some View {
        let main = app.atlas.roads.filter { $0.kind == .main && !$0.states.contains("HI") && $0.miles > 100 }
        let lit = main.filter { ($0.digits ?? 0) % 2 == (isEven ? 0 : 1) }, pale = main.filter { ($0.digits ?? 0) % 2 != (isEven ? 0 : 1) }
        Say(isEven ? "Even numbers run east and west." : "Odd numbers run north and south.", lead: true)
        LitMap(lit: lit, pale: pale).padding(.top, 14)
        Choice(options: [(true, "Even"), (false, "Odd")], value: $isEven, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.horizontal, Look.side).padding(.top, 10)
        Say("This works for Interstates and for US highways. So if you are on I-70, you are going east or west, even when the road bends for a while.")
        Say("With three numbers it is different. There the first number counts, and the last two only tell you which main road it branches from.")
        Examples(isEven ? "East and west" : "North and south", isEven ? ["I-10", "I-40", "I-80"] : ["I-5", "I-35", "I-95"])
    }
}

private struct GrowLesson: View {
    @Environment(AppModel.self) private var app
    @State private var isUS = false
    @State private var isEven = false
    @State private var at = 0.0
    private var line: [Road] {
        let ids = isUS ? (isEven ? ["US-2-W", "US-6", "US-12", "US-20", "US-30", "US-40", "US-50", "US-60", "US-70", "US-80", "US-90"] : ["US-1", "US-11", "US-21", "US-31", "US-41", "US-51", "US-61", "US-71", "US-81", "US-91", "US-101"])
            : (isEven ? ["I-10", "I-20", "I-30", "I-40", "I-70", "I-80", "I-90", "I-94"] : ["I-5", "I-15", "I-25", "I-35", "I-45", "I-55", "I-65", "I-75", "I-85", "I-95"])
        return ids.compactMap(app.road)
    }
    var body: some View {
        let all = line, now = all[min(Int(at.rounded()), all.count - 1)]
        Say(isUS ? "US highways count the other way around: from the east and from the north." : "Interstate numbers start low in the west and in the south.", lead: true)
        ZStack {
            LitMap(lit: [now], pale: all.filter { $0 != now }, width: 4.5)
            SignsOnMap(spots: [(now.sign, now.outline.max { $0.count < $1.count }.map { $0[$0.count / 2] } ?? now.middle)], height: 34)
        }
        .padding(.top, 14)
        HStack(spacing: 12) {
            Text(all.first?.number ?? "").font(.strong)
            Slider(value: $at, in: 0...Double(max(all.count - 1, 1)), step: 1).tint(Look.greenText).accessibilityLabel("Road number").accessibilityValue(now.title)
            Text(all.last?.number ?? "").font(.strong)
        }
        .padding(.horizontal, Look.side).padding(.top, 8)
        VStack(spacing: 8) {
            Choice(options: [(false, "Interstates"), (true, "US highways")], value: $isUS, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner))
            Choice(options: [(false, "North and south"), (true, "East and west")], value: $isEven, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner))
        }
        .padding(.horizontal, Look.side).padding(.top, 14)
        .onChange(of: isUS) { at = min(at, Double(line.count - 1)) }
        .onChange(of: isEven) { at = min(at, Double(line.count - 1)) }
        Say("I-5 is on the Pacific and I-95 is on the Atlantic. I-10 is down by the Gulf and I-90 is up near Canada.")
        Say("The US highways are older and count the opposite way. US 1 is on the Atlantic and US 101 is on the Pacific. That way the same number is rarely used twice in one place.")
        Say("Numbers that end in 0 or 5 were kept for the longest and most important Interstates.")
    }
}

private struct ThreeLesson: View {
    @Environment(AppModel.self) private var app
    @State private var first = 4
    var body: some View {
        let even = first % 2 == 0
        Say("On an Interstate, the last two numbers name the main road it branches from. The first number says what the road does.", lead: true)
        HStack(spacing: 18) {
            SignView(RoadSign(family: "i", text: "\(first)70"), height: 92)
            VStack(alignment: .leading, spacing: 6) {
                part("\(first)", even ? "Goes around the city or through it" : "Leads into the city and ends there")
                part("70", "A branch of I-70")
            }
        }
        .padding(.horizontal, Look.side).padding(.top, 22)
        Junction(isAround: even).frame(height: 190).padding(.top, 10)
        Text("First number").font(.strong).padding(.horizontal, Look.side).padding(.top, 10)
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(1..<10) { n in
                    Button { withAnimation(.snappy) { first = n } } label: { Text("\(n)").font(.sign(19, .heavy)).foregroundStyle(n == first ? .white : Look.ink).frame(width: 44, height: 44).background(n == first ? Look.asphalt : Look.tint, in: .rect(cornerRadius: 8)) }.buttonStyle(.plain).accessibilityAddTraits(n == first ? .isSelected : [])
                }
            }
            .padding(.horizontal, Look.side)
        }
        .scrollIndicators(.hidden).padding(.top, 8)
        Say("An even first number usually means that the road leaves an Interstate and comes back to one. An odd first number usually means that it ends in the city, at an airport or at a harbor.")
        Say("Not every state sticks to this, so treat it as a good guess.")
        Examples(even ? "Around the city" : "Into the city", app.atlas.roads.filter { $0.kind == .city && $0.number.count == 3 && $0.number.hasPrefix("\(first)") }.sorted { $0.miles > $1.miles }.prefix(5).map(\.id)) { $0.whereabouts }
    }
    private func part(_ n: String, _ says: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(n).font(.sign(24, .heavy, relativeTo: .title2)).foregroundStyle(Look.greenText); Text(says).font(.sign(16, .medium)) }.accessibilityElement(children: .combine)
    }
}

/// A city with one Interstate through it and one road that goes around or in.
private struct Junction: View {
    let isAround: Bool
    var body: some View {
        Canvas { c, size in
            let mid = CGPoint(x: size.width / 2, y: size.height * 0.52), r = size.height * 0.36
            c.fill(Path(ellipseIn: CGRect(x: mid.x - r * 0.72, y: mid.y - r * 0.6, width: r * 1.44, height: r * 1.2)), with: .color(Look.land))
            func road(_ p: Path, _ color: Color) {
                c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 13, lineCap: .butt, lineJoin: .round))
                c.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, dash: [9, 8]))
            }
            let main = Path { $0.move(to: CGPoint(x: 0, y: mid.y)); $0.addLine(to: CGPoint(x: size.width, y: mid.y)) }
            let side = Path { p in
                if isAround { p.addArc(center: mid, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) }
                else { p.move(to: CGPoint(x: mid.x - r * 2, y: mid.y)); p.addCurve(to: CGPoint(x: mid.x, y: mid.y - r * 0.5), control1: CGPoint(x: mid.x - r * 1.2, y: mid.y - r * 0.9), control2: CGPoint(x: mid.x - r * 0.8, y: mid.y - r * 0.5)) }
            }
            road(side, Look.green)
            road(main, Look.asphalt)
            c.draw(Text("City").font(.fixedSign(15, .bold)).foregroundStyle(Look.quiet), at: CGPoint(x: mid.x + (isAround ? 0 : r * 0.36), y: mid.y - r * (isAround ? 0.4 : 0.36)))
        }
        .accessibilityLabel(isAround ? "A road that leaves the Interstate, goes around the city and joins it again" : "A road that leaves the Interstate and ends in the city")
    }
}

private struct SameLesson: View {
    @Environment(AppModel.self) private var app
    @State private var number = "295"
    var body: some View {
        let roads = app.atlas.roads.filter { $0.kind == .city && $0.number == number }
        Say("A three-number road only has to be different from the others in its own state.", lead: true)
        ZStack {
            LitMap(lit: [])
            SignsOnMap(spots: roads.map { ($0.sign, $0.middle) }, height: 28)
        }
        .padding(.top, 14)
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(["295", "495", "270", "470", "195", "405", "110"], id: \.self) { n in
                    Button { withAnimation(.snappy) { number = n } } label: { Text(n).font(.sign(17, .heavy)).foregroundStyle(n == number ? .white : Look.ink).padding(.horizontal, 14).frame(height: 44).background(n == number ? Look.asphalt : Look.tint, in: .rect(cornerRadius: 8)) }.buttonStyle(.plain).accessibilityAddTraits(n == number ? .isSelected : [])
                }
            }
            .padding(.horizontal, Look.side)
        }
        .scrollIndicators(.hidden).padding(.top, 10)
        Say("Every city that grew along I-95 needed roads around it, and there are only nine numbers to put in front. So each state starts again.")
        Say("When somebody says “take 295”, ask where they are. Mileway always shows the place under the number.")
        Examples("\(Words.count(roads.count, "road")) called \(number)", roads.map(\.id)) { r in "\(r.whereabouts), \(Settings.shared.units.text(r.miles))" }
    }
}

private struct SplitLesson: View {
    @Environment(AppModel.self) private var app
    @State private var isTexas = false
    var body: some View {
        let ids = isTexas ? ["I-35", "I-35W-TX", "I-35E-TX"] : ["I-35", "I-35W-MN", "I-35E-MN"]
        let box = isTexas ? [-97.75, 31.75, -96.3, 33.45] : [-93.75, 44.55, -92.65, 45.5]
        Say("I-35 splits in two twice, so that two neighbor cities each get their own road.", lead: true)
        ZStack(alignment: .bottomLeading) {
            RoadMap(shows: MapShows(look: .standard, kinds: [], signs: false), lines: lines(ids), marks: marks(ids, box), view: MapAim(aim: .box(box), turn: isTexas ? 1 : 0), isInteractive: false,
                    summary: isTexas ? "I-35 splits around Fort Worth and Dallas" : "I-35 splits around Minneapolis and St. Paul")
                .frame(height: 320)
        }
        .padding(.top, 16)
        Choice(options: [(false, "Minnesota"), (true, "Texas")], value: $isTexas, isFull: true).background(Look.tint, in: .rect(cornerRadius: Look.corner)).padding(.horizontal, Look.side).padding(.top, 12)
        Say(isTexas ? "I-35W goes through Fort Worth and I-35E goes through Dallas. North of the two cities they meet again, near Denton." : "I-35W goes through Minneapolis and I-35E goes through St. Paul. They meet again north of the two cities.")
        Say("The letters mean west and east. I-69 has letters too, in the south of Texas. Many other roads once had them, but most got a number of their own.")
        Examples("The four halves", ["I-35W-TX", "I-35E-TX", "I-35W-MN", "I-35E-MN"])
    }
    private func lines(_ ids: [String]) -> [MapLine] {
        let ink = UIColor(Color(light: 0x17191A, dark: 0xE9EFEC)), green = UIColor(Look.greenText)
        return ids.compactMap(app.road).map { r in MapLine(id: r.id + "-split", points: app.atlas.line(r).parts.map(\.points), color: r.id == "I-35" ? ink : green, width: 6, hasPaint: true) }
    }
    private func marks(_ ids: [String], _ box: [Double]) -> [MapMark] {
        ids.compactMap(app.road).map { r in
            let line = app.atlas.line(r)
            let low = Coordinate(lon: (box[0] + box[2]) / 2, lat: box[1] + 0.07)
            // The two halves run close together, so their signs sit at different heights.
            return MapMark(at: line.point(at: r.id == "I-35" ? line.nearest(to: low).mile : r.miles * (r.id.hasPrefix("I-35W") ? 0.36 : 0.68)), kind: .big, sign: r.sign)
        }
    }
}

private struct MissingLesson: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let us = ["US-50", "US-60"].compactMap(app.road), around = ["I-40", "I-70"].compactMap(app.road)
        Say("I-50 and I-60 would have crossed the same states as US 50 and US 60. That would only mix people up.", lead: true)
        ZStack {
            LitMap(lit: us, pale: around, width: 4)
            SignsOnMap(spots: us.map { r in (r.sign, r.outline.max { $0.count < $1.count }.map { $0[$0.count / 2] } ?? r.middle) }, height: 32)
        }
        .padding(.top, 14)
        Say("US highways count from the north and Interstates count from the south. The two meet in the middle of the country, right where 50 and 60 would be. So those two numbers were left out.")
        Examples("The roads in the middle", ["US-50", "US-60", "I-40", "I-70"])
    }
}

private struct ExitLesson: View {
    @Environment(AppModel.self) private var app
    @State private var here = 184.0
    private let goal = 262.0
    var body: some View {
        Say("In most states the exit number is the mile. So you can work out how far you still have to go.", lead: true)
        VStack(spacing: 0) {
            GreenSign {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) { Text("You passed").font(.sign(15, .semibold)); Text("Exit \(Int(here))").font(.sign(28, .heavy, relativeTo: .title)).monospacedDigit() }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) { Text("You want").font(.sign(15, .semibold)); Text("Exit \(Int(goal))").font(.sign(28, .heavy, relativeTo: .title)) }
                }
            }
            Text(Int(goal - here) == 0 ? "This is your exit" : "\(Int(goal - here)) miles to go").font(.sign(24, .heavy, relativeTo: .title2)).monospacedDigit().padding(.top, 18).contentTransition(.numericText())
            Slider(value: $here, in: 100...goal, step: 1).tint(Look.greenText).padding(.top, 6).accessibilityLabel("The last exit you passed").accessibilityValue("Exit \(Int(here))")
            Text("Slide to drive").font(.small).foregroundStyle(Look.quiet)
        }
        .padding(.horizontal, Look.side).padding(.top, 18)
        Say("The miles start at zero at the west or south edge of each state, or where the road begins. Going east or north the numbers grow. Going west or south they count down to zero, and then a new state begins.")
        Say("The small green posts beside the road show the same miles. They help when you call for help and have to say where you are.")
        Say("A few states in the Northeast count exits one by one instead: 1, 2, 3. There the number says nothing about the distance. On I-19 in Arizona the numbers were set in kilometers.")
        Examples("See the exits on a road", ["I-70", "I-95", "I-19"]) { $0.route }
    }
}

private struct KindsLesson: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Say("The shape of the sign tells you who gave the road its number.", lead: true)
        VStack(alignment: .leading, spacing: 24) {
            row(RoadSign(family: "i", text: "70"), "Interstate", "Built to one plan, most of it since 1956. You get exits instead of corners, and almost never a traffic light.")
            row(RoadSign(family: "us", text: "50"), "US highway", "Numbered since 1926. It can be a freeway, a country road or a main street, all on the same day.")
            row(RoadSign(family: "CO", text: "470"), "State highway", "Each state numbers its own. The shape of the sign changes from state to state.")
            row(RoadSign(family: "name", text: "E-470"), "Toll road", "Some have only a name. You pay to use them, and the money pays for the road.")
        }
        .padding(.horizontal, Look.side).padding(.top, 24)
        Say("The states look after the Interstates and the US highways too. The number only says which list a road is on.")
        Examples("One of each", ["I-70", "US-50", "CO-470", "e470"])
    }
    private func row(_ s: RoadSign, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 18) {
            SignView(s, height: s.family == "name" ? 40 : 60).frame(width: 82)
            VStack(alignment: .leading, spacing: 3) { Text(title).font(.sign(20, .heavy, relativeTo: .title3)); Text(text).font(.reading).lineSpacing(3) }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WordsLesson: View {
    var body: some View {
        Say("People use these words all the time, and not always in the same way.", lead: true)
        VStack(alignment: .leading, spacing: 0) {
            word("Freeway", "A road with no traffic lights and no crossings. You get on and off by ramps. Every Interstate should be one.")
            word("Expressway", "In some places the same as a freeway. In others it is a fast road that still has a few traffic lights.")
            word("Turnpike", "A toll road, mostly in the East. The name is from the days when a pole across the road was turned aside once you had paid.")
            word("Parkway", "A road made for the view, often without trucks. In some cities it is just a name for a big street.")
            word("Beltway", "A road that circles a city. People also say loop or ring.")
            word("Spur", "A short road that branches off, leads into a town and ends there.")
            word("Business route", "The old way through the middle of a town, after the main road was moved around it. On an Interstate its sign is green instead of red and blue.")
            word("Interchange", "The place where you get from one road to another by ramps, without crossing traffic. Every exit of a freeway is one.")
            word("Concurrency", "What road experts call it when two or more numbers share the same road. In Mileway we simply say that they share the road.")
        }
        .padding(.horizontal, Look.side).padding(.top, 14)
        Examples("One of each", ["mass-pike", "blue-ridge", "I-435", "I-180-WY"]) { ["mass-pike": "A turnpike", "blue-ridge": "A parkway", "I-435": "A beltway", "I-180-WY": "A spur"][$0.id] }
    }
    private func word(_ w: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(w).font(.sign(20, .heavy, relativeTo: .title3)).foregroundStyle(Look.greenText)
            Text(text).font(.reading).lineSpacing(3)
            Rule().padding(.top, 13)
        }
        .padding(.top, 13).accessibilityElement(children: .combine)
    }
}

private struct SharedLesson: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let pairs = Self.longest(app)
        Say("Sometimes two highways need the same way through. Then they share one road, and you see both signs.", lead: true)
        GreenSign {
            VStack(spacing: 12) {
                HStack(spacing: 18) { SignView(RoadSign(family: "i", text: "90"), height: 62); SignView(RoadSign(family: "i", text: "94"), height: 62) }
                Text("Madison  Chicago").font(.sign(24, .bold, relativeTo: .title2))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Look.side).padding(.top, 18).accessibilityLabel("A green sign with the signs of I-90 and I-94")
        Say("It saves money and land, because one road does the work of two. Later they part, and each goes its own way. Watch the signs there, or you follow the wrong one.")
        Say("Now and then one road carries the signs for north and south at once. That happens when two roads from different directions meet for a few miles.")
        Heading("The longest shared stretches").padding(.horizontal, Look.side).padding(.top, 32).padding(.bottom, 4)
        ForEach(pairs.indices, id: \.self) { i in
            let (a, b, miles) = pairs[i]
            Button { app.open(.road(a.id, .connections)) } label: {
                HStack(spacing: 10) {
                    SignView(a, height: 36); SignView(b, height: 36)
                    Text("\(a.short) and \(b.short)").font(.strong)
                    Spacer(minLength: 0)
                    Text(Settings.shared.units.text(miles.rounded())).font(.strong).foregroundStyle(Look.quiet)
                }
                .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.vertical, 11)
            }
            .buttonStyle(QuietPress())
            Rule().padding(.leading, Look.side)
        }
    }
    /// The longest stretches that two main Interstates share.
    private static func longest(_ app: AppModel) -> [(Road, Road, Double)] {
        var found: [String: (Road, Road, Double)] = [:]
        for r in app.atlas.roads where r.kind == .main {
            for s in app.atlas.detail(r)?.shared ?? [] {
                guard let o = app.road(s.road), o.kind == .main else { continue }
                let key = [r.id, o.id].sorted().joined()
                if s.miles > (found[key]?.2 ?? 0) { found[key] = r.miles > o.miles ? (r, o, s.miles) : (o, r, s.miles) }
            }
        }
        return found.values.sorted { $0.2 > $1.2 }.prefix(5).map { $0 }
    }
}

private struct NamesLesson: View {
    @Environment(AppModel.self) private var app
    @State private var id = "I-90"
    var body: some View {
        Say("The number stays the same, but the name changes from city to city. Many of the names are older than the number.", lead: true)
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(["I-90", "I-95", "I-10", "I-5", "I-76-OH"], id: \.self) { r in
                    if let road = app.road(r) { Button { withAnimation(.snappy) { id = r } } label: { SignView(road, height: 40).padding(8).background(id == r ? Look.bar : Look.tint, in: .rect(cornerRadius: 9)) }.buttonStyle(.plain).accessibilityLabel(road.title).accessibilityAddTraits(id == r ? .isSelected : []) }
                }
            }
            .padding(.horizontal, Look.side)
        }
        .scrollIndicators(.hidden).padding(.top, 18)
        if let r = app.road(id), let d = app.atlas.detail(r) {
            VStack(spacing: 0) { ForEach(d.names.prefix(8), id: \.name) { n in Fact(n.name, Settings.shared.units.text(n.miles)) } }.padding(.horizontal, Look.side).padding(.top, 10)
        }
        Say("People on the radio often use the name, because everyone in town knows it. Visitors only see the number on the sign. On every road’s History page you find both.")
    }
}

private struct RulesLesson: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Say("The rules are good, but the map came first. These roads don’t fit.", lead: true)
        LitMap(lit: ["US-101", "US-6", "I-85", "I-26", "I-99"].compactMap(app.road), width: 3.5).padding(.top, 14)
        let notes = ["US-101": "It is no branch of US 1. The 10 counts as its first digit, so it is a main road like US 1 to US 91.", "US-6": "A low number should be in the north. This one wanders down to California.", "I-85": "Odd, but from Atlanta to Virginia it runs more east than north.", "I-26": "Even, but much of it goes north and south.", "I-99": "By its number it should lie close to the Atlantic. A congressman wrote it into a law for Pennsylvania instead.", "I-H3": "An odd number on a road that is signed east and west.", "I-180-WY": "An Interstate with traffic lights."]
        Heading("The odd ones").padding(.horizontal, Look.side).padding(.top, 28).padding(.bottom, 4)
        RoadList(roads: ["US-101", "US-6", "I-85", "I-26", "I-99", "I-H3", "I-180-WY"].compactMap(app.road), note: { notes[$0.id] })
    }
}
