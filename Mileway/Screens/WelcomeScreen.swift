import MilewayKit
import SwiftUI

/// Says what the app is, once, before anything else. It asks for nothing. Settings opens it again.
struct WelcomeScreen: View {
    /// Opened from Settings by someone who knows the app already.
    var isAgain = false
    let start: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    country
                    GreenSign {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Mileway").font(.sign(38, .heavy, relativeTo: .largeTitle)).accessibilityAddTraits(.isHeader)
                            Text("Explore every major US highway").font(.sign(20, .bold, relativeTo: .title3)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, -26)
                    VStack(alignment: .leading, spacing: 20) {
                        row(.atlas, "See where any highway goes", "Tap one on the map, or search for a number, a name or a city.")
                        row(.mountain, "Ride along in 3D", "Past its mountains, towns and parks.")
                        row(.locate, "Find out what road you’re on", "Handy on a trip, for the passenger.")
                    }
                    .padding(.horizontal, Look.side).padding(.top, 26).padding(.bottom, 20)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 10) {
                Button(isAgain ? "Done" : "Start", action: start).buttonStyle(MainButton()).accessibilityIdentifier("start")
                Text("No sign-up. The highways work offline too.").font(.small).foregroundStyle(Look.quiet).multilineTextAlignment(.center)
            }
            .padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 12)
        }
        .page()
    }

    /// The Interstates on the shape of the country, with I-70 in green as on the map that follows.
    private var country: some View {
        let main = app.atlas.roads.filter { $0.kind == .main && !$0.states.contains("HI") && $0.id != "I-70" }
        var lines: [Sketch.Line] = main.map { Sketch.Line(id: $0.id, points: $0.outline, color: Look.ink, width: 1.7) }
        if let first = app.road("I-70") { lines.append(Sketch.Line(id: first.id, points: first.outline, color: Look.greenText, width: 5)) }
        return Sketch(lines: lines)
            // As high as the screen allows, so that everything below fits on a small iPhone too.
            .frame(maxWidth: .infinity).containerRelativeFrame(.vertical) { height, _ in min(max(height - 376, 150), 270) }
            .padding(.horizontal, 6).padding(.top, 10).padding(.bottom, 34)
            .background { Look.tint.ignoresSafeArea(edges: .top) }
    }

    private func row(_ glyph: Glyph, _ title: String, _ under: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Icon(glyph, size: 22).foregroundStyle(.white).frame(width: 44, height: 44).background(Look.asphalt, in: .rect(cornerRadius: Look.corner))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.strong)
                Text(under).font(.sign(15.5, .regular)).foregroundStyle(Look.quiet).lineSpacing(2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
