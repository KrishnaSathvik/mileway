import MilewayKit
import SwiftUI

/// What the signs along the road mean. The big green one can be taken apart.
struct SignsPage: View {
    @Environment(AppModel.self) private var app
    @State private var part = GreenPart.exit

    enum GreenPart: String, CaseIterable { case exit, road, way, town, arrow
        var title: String { switch self { case .exit: "The exit number"; case .road: "The road you get to"; case .way: "The direction"; case .town: "The city"; case .arrow: "The arrow" } }
        var text: String {
            switch self {
            case .exit: "It sits on top of the sign. If it is on the right side, the exit is on the right. In most states the number is also the mile."
            case .road: "The road that starts at this exit. Look for its shape and number, not only for the city."
            case .way: "North, south, east or west tells you which half of the road to take. Pick the wrong one and you drive away from where you want to go."
            case .town: "A large place further along that road. It can be hours away, so it shows the way and not the next stop."
            case .arrow: "It points at the lane that leaves the road. Two arrows mean that two lanes go there."
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageBar("Road signs")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Tap a part of the sign.").font(.reading).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 8)
                    overhead.padding(.horizontal, 14).padding(.top, 12)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(part.title).font(.sign(22, .heavy, relativeTo: .title2))
                        Text(part.text).font(.reading).lineSpacing(3).frame(minHeight: 92, alignment: .top)
                    }
                    .padding(.horizontal, Look.side).padding(.top, 16).accessibilityElement(children: .combine)

                    Heading("The shape tells you the kind").padding(.horizontal, Look.side).padding(.top, 22).padding(.bottom, 6)
                    row(SignView(RoadSign(family: "i", text: "80"), height: 58), "Interstate", "Red and blue. It is part of the national network of freeways.")
                    row(SignView(RoadSign(family: "us", text: "20"), height: 54), "US highway", "Black on white, shaped like a badge. These are the older national roads.")
                    row(SignView(RoadSign(family: "hist", text: "66"), height: 52), "Historic route", "Brown means history, parks and sights. The road is kept because of its past.")
                    row(BusinessSign(text: "70"), "Business route", "Green, in the shape of an Interstate. It leaves the freeway and goes through the town. Most come back to the freeway.")
                    row(TollSign(), "Toll", "You have to pay from here on. Many roads take a picture of your plate and send a bill.")
                    row(MileSign(mile: 212), "Mile marker", "A small post beside the road. It counts the miles from the state line, or from where the road begins, so it says exactly where you are.")

                    Heading("Signs of the states").padding(.horizontal, Look.side).padding(.top, 34)
                    Text("Most states picked a shape of their own for their highways. A few use a plain circle. Some examples:").font(.reading).padding(.horizontal, Look.side).padding(.top, 6)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 18) {
                        ForEach(["CA/99", "CO/470", "TX/45", "FL/528", "NY/27", "NJ/42", "OH/8", "GA/400"], id: \.self) { s in
                            let p = s.split(separator: "/").map(String.init)
                            VStack(spacing: 7) { SignView(RoadSign(family: p[0], text: p[1]), height: 50); Text(States.name(p[0])).font(.small).foregroundStyle(Look.quiet) }.accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, Look.side).padding(.top, 18)
                    Text("Mileway draws some of the state signs in a simpler way than they look on the road.").font(.small).foregroundStyle(Look.quiet).padding(.horizontal, Look.side).padding(.top, 14)

                    Heading("What the colors mean").padding(.horizontal, Look.side).padding(.top, 34).padding(.bottom, 4)
                    VStack(spacing: 0) {
                        color(0x006747, "Green", "Where roads and exits lead"); color(0x003F87, "Blue", "Gas, food, rest areas and hospitals"); color(0x6A3B1C, "Brown", "Parks, history and other sights")
                        color(0xFFCD00, "Yellow", "Take care, something is coming up"); color(0xF26A21, "Orange", "People are working on the road"); color(0xAF1E2D, "Red", "Stop, or do not go this way")
                    }
                    .padding(.horizontal, Look.side)
                    Button("How road numbers work") { app.open(.lessons) }.buttonStyle(SecondButton()).padding(.horizontal, Look.side).padding(.top, 28)
                }
                .padding(.bottom, 40)
            }
        }
        .page()
    }

    private var overhead: some View {
        VStack(alignment: .trailing, spacing: -3) {
            piece(.exit) {
                HStack(alignment: .firstTextBaseline, spacing: 7) { Text("EXIT").font(.fixedSign(17, .bold)); Text("261").font(.fixedSign(26, .heavy)) }
                    .padding(.horizontal, 14).padding(.vertical, 7).background(Look.green, in: .rect(cornerRadius: 8)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.white, lineWidth: 2).padding(2) }
            }
            .padding(.trailing, 8)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        piece(.road) { SignView(RoadSign(family: "i", text: "25"), height: 58) }
                        piece(.way) { (Text("N").font(.fixedSign(29, .bold)) + Text("ORTH").font(.fixedSign(23, .bold))).padding(6) }
                    }
                    piece(.town) { Text("Fort Collins").font(.fixedSign(31, .bold)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 6).padding(.vertical, 2) }
                }
                Spacer(minLength: 0)
                piece(.arrow) { GlyphShape(glyph: .up).stroke(.white, style: StrokeStyle(lineWidth: 6, lineCap: .square, lineJoin: .miter)).rotationEffect(.degrees(40)).frame(width: 52, height: 52).padding(8) }
            }
            .padding(18).frame(maxWidth: .infinity)
            .background(Look.green, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.white, lineWidth: 2.5).padding(3).allowsHitTesting(false) }
        }
        .foregroundStyle(.white)
    }

    private func piece<V: View>(_ p: GreenPart, @ViewBuilder _ v: () -> V) -> some View {
        Button { withAnimation(.snappy) { part = p } } label: {
            v().padding(4).overlay { if part == p { RoundedRectangle(cornerRadius: 9).strokeBorder(Look.yellow, lineWidth: 3) } }.contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(p.title).accessibilityAddTraits(part == p ? .isSelected : []).accessibilityIdentifier("sign-" + p.rawValue)
    }

    private func row<V: View>(_ sign: V, _ title: String, _ text: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                sign.frame(width: 78)
                VStack(alignment: .leading, spacing: 2) { Text(title).font(.strong); Text(text).font(.sign(15.5, .regular)).foregroundStyle(Look.quiet).lineSpacing(2) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Look.side).padding(.vertical, 13)
            Rule().padding(.leading, 116)
        }
        .accessibilityElement(children: .combine)
    }
    private func color(_ hex: UInt32, _ name: String, _ text: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 6).fill(Color(hex: hex)).frame(width: 46, height: 30)
                VStack(alignment: .leading, spacing: 1) { Text(name).font(.strong); Text(text).font(.small).foregroundStyle(Look.quiet) }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BusinessSign: View {
    let text: String
    var body: some View {
        SignView(RoadSign(family: "i", text: ""), height: 58).hidden()
            .overlay {
                Canvas { c, size in
                    let s = size.height / 19.967
                    let shape = Path(Drawn.path("M19.467 7.728C19.467 13.477 15.402 18.278 9.983 19.424C4.564 18.278 .499 13.477 .499 7.728C.499 6.666 .638 5.636 .898 4.656C1.308 3.331 2.032 1.694 2.836 .607C3.944 .915 5.11 1.08 6.315 1.08C7.589 1.08 8.819 .896 9.983 .553C11.146 .896 12.377 1.08 13.651 1.08C14.855 1.08 16.022 .915 17.129 .607C17.934 1.694 18.658 3.331 19.068 4.656C19.328 5.636 19.467 6.666 19.467 7.728Z")).applying(CGAffineTransform(scaleX: s, y: s))
                    c.fill(shape, with: .color(Color(hex: 0x006747)))
                    c.stroke(shape, with: .color(.white), lineWidth: 1.6)
                    c.draw(Text("BUSINESS").font(.fixedSign(8, .bold)).foregroundStyle(.white), at: CGPoint(x: size.width / 2, y: 8.5))
                    c.draw(Text(text).font(.fixedSign(29, .bold)).foregroundStyle(.white), at: CGPoint(x: size.width / 2, y: 32))
                }
            }
    }
}

private struct TollSign: View {
    var body: some View {
        Text("TOLL").font(.fixedSign(20, .heavy)).foregroundStyle(Color(hex: 0x17191A)).padding(.horizontal, 10).padding(.vertical, 8)
            .background(Look.yellow, in: .rect(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Color(hex: 0x17191A), lineWidth: 2).padding(1.5) }
    }
}

private struct MileSign: View {
    let mile: Int
    var body: some View {
        VStack(spacing: 0) {
            Text("MILE").font(.fixedSign(9.5, .bold))
            ForEach(Array(String(mile)).indices, id: \.self) { i in Text(String(Array(String(mile))[i])).font(.fixedSign(19, .heavy)).padding(.vertical, -2) }
        }
        .foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 6)
        .background(Look.green, in: .rect(cornerRadius: 5)).overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.white, lineWidth: 1.4).padding(1.2) }
    }
}

// MARK: How the highways were built

/// Slide through the years. The road under the years is the slider.
struct TimeMachinePage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var at = 0

    var body: some View {
        let all = app.content.moments
        VStack(spacing: 0) {
            PageBar("How they were built")
            if all.indices.contains(at) {
                let m = all[at]
                let now = m.roads.compactMap(app.road), before = Set(all.prefix(at).flatMap(\.roads)).subtracting(m.roads).compactMap(app.road)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Sketch(lines: before.map { .init(id: $0.id, points: $0.outline, color: Look.quiet.opacity(0.55), width: 1.8) } + now.map { .init(id: $0.id, points: $0.outline, color: Look.greenText, width: 4) },
                               states: now.contains { $0.states == ["HI"] } ? ["HI"] : nil)
                            .aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 8).padding(.top, 6)
                        Text(String(m.year)).font(.sign(66, .heavy, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(Look.greenText).contentTransition(.numericText(value: Double(m.year))).padding(.top, 6)
                        Text(m.title).font(.sign(25, .heavy, relativeTo: .title)).padding(.top, -6)
                        Text(m.text).font(.sign(18, .regular)).lineSpacing(4).padding(.top, 8).frame(minHeight: 96, alignment: .top)
                        if !now.isEmpty {
                            ScrollView(.horizontal) {
                                HStack(spacing: 14) { ForEach(now) { r in Button { app.open(.road(r.id)) } label: { SignView(r, height: r.sign.family == "name" ? 30 : 44).frame(minHeight: 48) }.buttonStyle(QuietPress()).accessibilityLabel(r.title) } }
                            }
                            .scrollIndicators(.hidden).padding(.top, 10)
                        }
                        Button { if let u = URL(string: m.source.url) { openURL(u) } } label: { Text("Source: \(m.source.title)").font(.small).underline().foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }.buttonStyle(QuietPress()).padding(.top, 14)
                    }
                    .padding(.horizontal, Look.side).padding(.bottom, 20).frame(maxWidth: .infinity, alignment: .leading)
                }
                YearRoad(years: all.map(\.year), at: $at)
                HStack(spacing: 10) {
                    Button { if at > 0 { withAnimation(.snappy) { at -= 1 } } } label: { Text("Earlier") }.buttonStyle(SecondButton()).disabled(at == 0).opacity(at == 0 ? 0.4 : 1)
                    Button { if at < all.count - 1 { withAnimation(.snappy) { at += 1 } } } label: { Text("Later") }.buttonStyle(MainButton()).disabled(at == all.count - 1).opacity(at == all.count - 1 ? 0.4 : 1).accessibilityIdentifier("later")
                }
                .padding(.horizontal, Look.side).padding(.top, 14).padding(.bottom, 10)
            }
        }
        .page()
        .onAppear { at = Launch.at.flatMap(Int.init).flatMap { y in all.firstIndex { $0.year >= y } } ?? all.firstIndex { $0.year == 1956 } ?? 0 }
        .sensoryFeedback(.selection, trigger: at)
    }
}

/// A strip of road with a marker for the year.
private struct YearRoad: View {
    let years: [Int]
    @Binding var at: Int
    var body: some View {
        GeometryReader { g in
            let w = g.size.width - 56
            ZStack(alignment: .leading) {
                Rectangle().fill(Look.asphalt)
                Path { p in p.move(to: CGPoint(x: 0, y: 22)); p.addLine(to: CGPoint(x: g.size.width, y: 22)) }.stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2.4, dash: [12, 11]))
                ForEach(years.indices, id: \.self) { i in Capsule().fill(.white.opacity(0.7)).frame(width: 2.5, height: 9).position(x: x(i, w), y: 7) }
                HereMark(size: 42, turn: 90).position(x: x(at, w), y: 22)
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let i = years.indices.min { abs(x($0, w) - v.location.x) < abs(x($1, w) - v.location.x) } ?? at
                if i != at { withAnimation(.snappy) { at = i } }
            })
        }
        .frame(height: 44)
        .accessibilityElement().accessibilityLabel("Year").accessibilityValue(String(years[at]))
        .accessibilityAdjustableAction { d in
            if d == .increment, at < years.count - 1 { at += 1 }
            if d == .decrement, at > 0 { at -= 1 }
        }
    }
    private func x(_ i: Int, _ w: CGFloat) -> CGFloat { 28 + w * CGFloat(i) / CGFloat(max(years.count - 1, 1)) }
}
