import MilewayKit
import Photos
import SwiftUI

/// A poster of one road, to share or keep.
struct PosterScreen: View {
    let road: Road
    @Environment(AppModel.self) private var app
    @State private var paper = PosterPaper.white
    @State private var showsStates = true
    @State private var picture: UIImage?
    @State private var saved: SaveState = .no
    enum SaveState { case no, done, refused, failed }

    var body: some View {
        VStack(spacing: 0) {
            SheetTop("Poster")
            ScrollView {
                VStack(spacing: 18) {
                    PosterArt(road: road, detail: app.atlas.detail(road), lines: app.atlas.line(road).parts.map(\.points), paper: paper, showsStates: showsStates, units: Settings.shared.units)
                        .frame(width: 1080, height: 1440).scaleEffect(0.27).frame(width: 1080 * 0.27, height: 1440 * 0.27)
                        .clipShape(.rect(cornerRadius: 4)).shadow(color: .black.opacity(0.22), radius: 9, y: 4).padding(.top, 10)
                        .accessibilityElement(children: .ignore).accessibilityLabel("Poster of \(road.title), \(road.route)")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { papers; Spacer(minLength: 8); states }
                        VStack(spacing: 14) { HStack(spacing: 8) { papers }; states }
                    }
                    .padding(.horizontal, Look.side)
                    HStack(spacing: 10) {
                        if let picture { ShareLink(item: Image(uiImage: picture), preview: SharePreview(road.title, image: Image(uiImage: picture))) { Text("Share") }.buttonStyle(MainButton()).accessibilityIdentifier("share-poster") }
                        else { Button("Share") {}.buttonStyle(MainButton()).disabled(true).opacity(0.5) }
                        Button(saved == .done ? "In your photos" : "Save to photos") { Task { await save() } }.buttonStyle(SecondButton()).disabled(saved == .done || picture == nil).accessibilityIdentifier("save-poster")
                    }
                    .padding(.horizontal, Look.side)
                    if saved == .refused {
                        VStack(spacing: 4) {
                            Text("Mileway may not add photos on this iPhone. You can allow it in Settings, or use Share instead.").font(.reading).multilineTextAlignment(.center)
                            Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.font(.strong).foregroundStyle(Look.greenText).frame(minHeight: 44)
                        }
                        .padding(.horizontal, Look.side)
                    }
                    if saved == .failed { Text("The poster could not be saved. Your iPhone may be full.").font(.reading).padding(.horizontal, Look.side) }
                }
                .padding(.bottom, 24)
            }
        }
        .page()
        .presentationDragIndicator(.visible)
        .task(id: "\(paper)\(showsStates)") { make() }
        .sensoryFeedback(.success, trigger: saved) { _, s in s == .done }
    }

    private var papers: some View {
        ForEach(PosterPaper.allCases, id: \.self) { p in
            Button { paper = p } label: { Circle().fill(p.back).overlay { Circle().strokeBorder(Look.line, lineWidth: 1) }.frame(width: 34, height: 34).padding(4).overlay { if p == paper { Circle().strokeBorder(Look.greenText, lineWidth: 3) } } }.buttonStyle(.plain).accessibilityLabel(p.label).accessibilityAddTraits(p == paper ? .isSelected : [])
        }
    }
    private var states: some View { Toggle("Show the states", isOn: $showsStates).font(.sign(15.5, .bold)).tint(Look.green).fixedSize() }

    private func make() {
        let r = ImageRenderer(content: PosterArt(road: road, detail: app.atlas.detail(road), lines: app.atlas.line(road).parts.map(\.points), paper: paper, showsStates: showsStates, units: Settings.shared.units).frame(width: 1080, height: 1440))
        r.scale = 2
        picture = r.uiImage
        saved = .no
    }

    private func save() async {
        guard let data = picture?.pngData() else { return }
        let allowed = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard allowed == .authorized || allowed == .limited else { saved = .refused; return }
        do {
            try await Self.add(data)
            saved = .done
        } catch { saved = .failed }
    }
    /// Photos does this work away from the main thread.
    nonisolated private static func add(_ data: Data) async throws {
        try await PHPhotoLibrary.shared().performChanges { PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil) }
    }
}

enum PosterPaper: String, CaseIterable { case white, asphalt, green
    var back: Color { switch self { case .white: Color(hex: 0xF7F8F6); case .asphalt: Color(hex: 0x17191A); case .green: Color(hex: 0x006747) } }
    var ink: Color { self == .white ? Color(hex: 0x17191A) : .white }
    var land: Color { switch self { case .white: Color(hex: 0xE3EAE6); case .asphalt: Color(hex: 0x25292B); case .green: Color(hex: 0x0B7755) } }
    var road: Color { self == .white ? Color(hex: 0x006747) : .white }
    var label: String { switch self { case .white: "White"; case .asphalt: "Dark"; case .green: "Green" } }
}

/// The poster itself, 1080 by 1440.
struct PosterArt: View {
    let road: Road
    let detail: RoadDetail?
    let lines: [[Coordinate]]
    let paper: PosterPaper
    let showsStates: Bool
    let units: Units

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                SignView(road, height: road.sign.family == "name" ? 92 : 190)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(units.number(road.miles)).font(.fixedSign(104, .heavy))
                    Text(units.word(for: road.miles)).font(.fixedSign(36, .semibold)).padding(.top, -14)
                }
            }
            drawing.frame(height: 640).padding(.horizontal, -30).padding(.top, 34)
            Spacer(minLength: 0)
            Text(road.title).font(.fixedSign(98, .heavy)).lineLimit(1).minimumScaleFactor(0.45)
            Text(road.route).font(.fixedSign(38, .semibold)).lineLimit(2).minimumScaleFactor(0.7).padding(.top, 2)
            if !cities.isEmpty {
                Rectangle().fill(paper.ink.opacity(0.35)).frame(height: 3).padding(.vertical, 26)
                Text(cities.joined(separator: "   ")).font(.fixedSign(31, .medium)).lineLimit(2).minimumScaleFactor(0.7).lineSpacing(6)
            }
            Text("Mileway").font(.fixedSign(24, .bold)).opacity(0.55).padding(.top, 30)
        }
        .padding(72)
        .foregroundStyle(paper.ink)
        .background(paper.back)
    }

    private var cities: [String] { detail.map { d in d.towns.filter { $0.rank == 1 }.sorted { $0.people > $1.people }.prefix(9).sorted { $0.mile < $1.mile }.map(\.name) } ?? [] }

    private var drawing: some View {
        Canvas { c, size in
            var b = road.box
            let grow = max(b[2] - b[0], b[3] - b[1]) * 0.04 + 0.01
            b = [b[0] - grow, b[1] - grow, b[2] + grow, b[3] + grow]
            let middle: Double = (b[1] + b[3]) / 2
            let k: Double = cos(middle * Double.pi / 180)
            let s: Double = min(size.width / ((b[2] - b[0]) * k), size.height / (b[3] - b[1]))
            let mid = Coordinate(lon: (b[0] + b[2]) / 2, lat: (b[1] + b[3]) / 2)
            func at(_ p: Coordinate) -> CGPoint { CGPoint(x: size.width / 2 + (p.lon - mid.lon) * k * s, y: size.height / 2 - (p.lat - mid.lat) * s) }
            if showsStates {
                for code in road.states { for ring in Outlines.states[code] ?? [] {
                    let p = Path { $0.addLines(ring.map(at)); $0.closeSubpath() }
                    c.fill(p, with: .color(paper.land)); c.stroke(p, with: .color(paper.back), lineWidth: 4)
                } }
            }
            for l in lines {
                let p = Path { $0.addLines(l.map(at)) }
                c.stroke(p, with: .color(paper.road), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
                c.stroke(p, with: .color(paper.back), style: StrokeStyle(lineWidth: 2.6, dash: [16, 15]))
            }
            for t in detail?.towns.filter({ $0.rank == 1 }) ?? [] {
                let line = lines.flatMap { $0 }.min { $0.miles(to: t.at) < $1.miles(to: t.at) } ?? t.at
                let p = at(line), dot = CGRect(x: p.x - 10, y: p.y - 10, width: 20, height: 20)
                c.fill(Path(ellipseIn: dot), with: .color(paper.back)); c.stroke(Path(ellipseIn: dot), with: .color(paper.ink), lineWidth: 5)
            }
        }
    }
}
