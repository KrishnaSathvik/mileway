import MilewayKit
import SwiftUI

/// The curved piece of road that carries signs. Slide it, or tap a sign.
struct RoadBand: View {
    let roads: [Road]
    @Binding var picked: String
    var top: Color = .clear
    /// Called when the person has picked a road here.
    var used: () -> Void = {}

    @State private var position = 0.0
    @State private var from: Double?
    @State private var told = 0
    private let gap = 70.0

    private var index: Int { roads.firstIndex { $0.id == picked } ?? 0 }

    var body: some View {
        BandArt(roads: roads, position: position, gap: gap) { tap($0) }
            .frame(height: BandArt.height)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { g in
                        let start = from ?? position
                        if from == nil { from = start }
                        position = limit(start - g.translation.width / gap)
                        tell(Int(position.rounded()))
                    }
                    .onEnded { g in
                        let start = from ?? position
                        from = nil
                        let end = Int(limit(start - g.predictedEndTranslation.width / gap).rounded())
                        withAnimation(.spring(duration: 0.45, bounce: 0.12)) { position = Double(end) }
                        tell(end)
                        used()
                    })
            .sensoryFeedback(.selection, trigger: told)
            .onAppear { position = Double(index); told = index }
            .onChange(of: picked) { if Int(position.rounded()) != index { slide() } }
            .onChange(of: roads.map(\.id)) { position = Double(index); told = index }
            .accessibilityElement()
            .accessibilityLabel("Choose a highway")
            .accessibilityValue(roads.indices.contains(index) ? roads[index].title : "")
            .accessibilityAdjustableAction { way in
                let i = min(max(index + (way == .increment ? 1 : -1), 0), roads.count - 1)
                if roads.indices.contains(i) { picked = roads[i].id }
                used()
            }
            .accessibilityIdentifier("band")
    }

    private func limit(_ v: Double) -> Double { min(max(v, -0.35), Double(max(roads.count - 1, 0)) + 0.35) }
    private func slide() { withAnimation(.spring(duration: 0.5, bounce: 0.1)) { position = Double(index) }; told = index }
    private func tap(_ i: Int) { withAnimation(.spring(duration: 0.45, bounce: 0.12)) { position = Double(i) }; tell(i); used() }
    private func tell(_ i: Int) {
        guard i != told, roads.indices.contains(i) else { return }
        told = i
        picked = roads[i].id
    }
}

/// Draws the band at any position between two signs, so that it can slide.
private struct BandArt: View, Animatable {
    let roads: [Road]
    var position: Double
    let gap: Double
    let tap: (Int) -> Void
    nonisolated var animatableData: Double { get { position } set { position = newValue } }

    static let radius = 1050.0, width = 78.0, height = 104.0

    var body: some View {
        GeometryReader { box in
            let w: Double = box.size.width, middle: Double = Self.radius - Self.width / 2, cy: Double = Self.radius + 3
            ZStack {
                Canvas { c, size in
                    let ring = Path { $0.addArc(center: CGPoint(x: w / 2, y: cy), radius: middle, startAngle: .degrees(-110), endAngle: .degrees(-70), clockwise: false) }
                    var under = ring
                    under.addLine(to: CGPoint(x: w * 1.5, y: size.height + 60))
                    under.addLine(to: CGPoint(x: -w * 0.5, y: size.height + 60))
                    under.closeSubpath()
                    c.fill(under, with: .color(Look.paper))
                    c.stroke(ring, with: .color(Look.paper), lineWidth: Self.width + 5)
                    c.stroke(ring, with: .color(Look.asphalt), lineWidth: Self.width)
                    // Paint between the signs.
                    for i in range where i < roads.count - 1 {
                        let a: Double = (Double(i) + 0.5 - position) * gap / middle
                        let near: Double = min(abs(a) * middle / gap, 1)
                        let side: Double = abs(a) < 0.001 ? 0 : (a > 0 ? 1 : -1)
                        let t: Double = a + (1 - near) * 0.09 * side * gap / middle
                        let px: Double = w / 2 + middle * sin(t), py: Double = cy - middle * cos(t)
                        let dx: Double = 7 * cos(t), dy: Double = 7 * sin(t)
                        var dash = Path()
                        dash.move(to: CGPoint(x: px - dx, y: py - dy))
                        dash.addLine(to: CGPoint(x: px + dx, y: py + dy))
                        c.stroke(dash, with: .color(.white), lineWidth: 3)
                    }
                }
                ForEach(range, id: \.self) { i in
                    let away: Double = Double(i) - position
                    let a: Double = away * gap / middle
                    let big: Double = max(0, 1 - abs(away))
                    let wide: Double = min(1, 1.25 / Double(SignArt.shape(roads[i].sign)))
                    let grown: Double = (37 + 26 * big) / 63 * wide
                    let x: Double = w / 2 + middle * sin(a)
                    let y: Double = cy - middle * cos(a)
                    let twin = hasTwin(i)
                    VStack(spacing: 1) {
                        SignView(roads[i], height: twin ? 45 : 63)
                        // Two different roads can carry the same number. The state tells them apart.
                        if twin { Text(roads[i].states.first ?? "").font(.sign(17, .bold, relativeTo: .caption)).foregroundStyle(.white).dynamicTypeSize(.large) }
                    }
                        .frame(height: 63)
                        .scaleEffect(grown)
                        .rotationEffect(.radians(a))
                        .position(x: x, y: y)
                        .onTapGesture { tap(i) }
                }
            }
        }
    }

    private func hasTwin(_ i: Int) -> Bool {
        [i - 1, i + 1].contains { roads.indices.contains($0) && roads[$0].sign == roads[i].sign && !roads[i].isLoop }
    }

    private var range: Range<Int> {
        guard !roads.isEmpty else { return 0..<0 }
        let c = Int(position.rounded()), lo = min(max(c - 4, 0), roads.count), hi = max(min(c + 5, roads.count), lo)
        return lo..<hi
    }
}
