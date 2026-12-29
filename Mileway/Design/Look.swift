import SwiftUI

/// The colors of the app. Sign green is the only accent; sign yellow always means "you are here".
enum Look {
    static let green = Color(light: 0x006747, dark: 0x006B4B)
    /// Green for words and lines, lighter at night so it can be read.
    static let greenText = Color(light: 0x006747, dark: 0x5CC79D)
    static let asphalt = Color(light: 0x17191A, dark: 0x232729)
    /// Behind the road band and the driving screen.
    static let night = Color(light: 0x17191A, dark: 0x0A0D0C)
    static let paper = Color(light: 0xFFFFFF, dark: 0x0F1513)
    static let raised = Color(light: 0xFFFFFF, dark: 0x1A2320)
    static let tint = Color(light: 0xECF2EE, dark: 0x1A2320)
    static let ink = Color(light: 0x17191A, dark: 0xF1F5F3)
    static let quiet = Color(light: 0x53605B, dark: 0xA3B3AB)
    static let line = Color(light: 0xD9E2DD, dark: 0x2C3934)
    static let yellow = Color(hex: 0xFFCD00)
    static let bar = Color(light: 0xC9D6CF, dark: 0x35443E)
    static let land = Color(light: 0xE4EDE8, dark: 0x25302B)

    static let corner: CGFloat = 10
    static let side: CGFloat = 20
}

extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}

extension CGColor {
    /// Made on its own rather than taken out of a UIColor that is gone a moment later.
    static func hex(_ hex: UInt32) -> CGColor { CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1) }
}

/// Overpass, the open lettering based on American highway signs. Grows with the person's text size.
extension Font {
    enum Weight2: String { case regular = "Regular", medium = "Medium", semibold = "SemiBold", bold = "Bold", heavy = "ExtraBold" }
    static func sign(_ size: CGFloat, _ weight: Weight2 = .medium, relativeTo style: TextStyle = .body) -> Font {
        .custom("OverpassMileway-" + weight.rawValue, size: size, relativeTo: style)
    }
    /// The same letters at one size, for signs and maps where there is no room to grow.
    static func fixedSign(_ size: CGFloat, _ weight: Weight2 = .medium) -> Font { .custom("OverpassMileway-" + weight.rawValue, fixedSize: size) }

    static let pageTitle = sign(34, .heavy, relativeTo: .largeTitle)
    static let heading = sign(22, .heavy, relativeTo: .title2)
    static let lead = sign(19, .semibold, relativeTo: .title3)
    static let reading = sign(17, .regular)
    static let strong = sign(17, .bold)
    static let small = sign(14.5, .medium, relativeTo: .subheadline)
    static let label = sign(13, .semibold, relativeTo: .footnote)
}

extension UIFont {
    static func sign(_ size: CGFloat, _ weight: Font.Weight2 = .bold) -> UIFont {
        UIFont(name: "OverpassMileway-" + weight.rawValue, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }
}

// MARK: Buttons

/// The one main action on a screen.
struct MainButton: ButtonStyle {
    var isFull = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.strong)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .frame(maxWidth: isFull ? .infinity : nil, minHeight: 50)
            .background(Look.green, in: .rect(cornerRadius: Look.corner))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.rect)
    }
}

struct SecondButton: ButtonStyle {
    var isFull = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.strong)
            .foregroundStyle(Look.greenText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .frame(maxWidth: isFull ? .infinity : nil, minHeight: 50)
            .background(Look.paper.opacity(0.01), in: .rect(cornerRadius: Look.corner))
            .overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(Look.greenText, lineWidth: 2) }
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.rect)
    }
}

/// A square button that floats on the map.
struct MapButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Look.ink)
            .frame(width: 46, height: 46)
            .background(Look.raised, in: .rect(cornerRadius: Look.corner))
            .shadow(color: .black.opacity(0.16), radius: 3, y: 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}

/// Rows and tiles dim a little when touched.
struct QuietPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.55 : 1).contentShape(.rect) }
}

/// A choice between a few words, one of them on asphalt.
struct Choice<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var value: Value
    var isFull = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { option in
                Button { withAnimation(.snappy(duration: 0.2)) { value = option.0 } } label: {
                    Text(option.1)
                        .font(.sign(14, option.0 == value ? .bold : .medium, relativeTo: .subheadline))
                        .foregroundStyle(option.0 == value ? Color.white : Look.quiet)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 10).frame(maxWidth: isFull ? .infinity : nil, minHeight: 38)
                        .background(option.0 == value ? Look.asphalt : .clear, in: .rect(cornerRadius: 7))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option.0 == value ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Look.raised, in: .rect(cornerRadius: Look.corner))
    }
}

extension View {
    /// The plain page every screen sits on.
    func page() -> some View { background(Look.paper.ignoresSafeArea()).foregroundStyle(Look.ink).tint(Look.greenText) }
    func floats() -> some View { shadow(color: .black.opacity(0.16), radius: 3, y: 1) }
}

/// A quiet line between rows.
struct Rule: View { var body: some View { Rectangle().fill(Look.line).frame(height: 1).accessibilityHidden(true) } }

/// A heading inside a page.
struct Heading: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.heading).foregroundStyle(Look.ink).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader) }
}
