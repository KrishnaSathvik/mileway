import SwiftUI

/// Reads the path commands used in drawings (M L H V C Q A Z, big and small letters).
enum Drawn {
    static func path(_ text: String) -> CGPath {
        let path = CGMutablePath()
        var numbers: [CGFloat] = [], command: Character = "M", at = CGPoint.zero, start = CGPoint.zero
        func run() {
            var i = 0
            func p(_ dx: Int = 0) -> CGPoint { CGPoint(x: numbers[i + dx], y: numbers[i + dx + 1]) }
            func rel(_ q: CGPoint) -> CGPoint { command.isLowercase ? CGPoint(x: q.x + at.x, y: q.y + at.y) : q }
            var first = true
            repeat {
                switch command.uppercased() {
                case "M":
                    guard numbers.count >= i + 2 else { return }
                    let q = rel(p())
                    if first { path.move(to: q); start = q } else { path.addLine(to: q) }
                    at = q; i += 2
                case "L":
                    guard numbers.count >= i + 2 else { return }
                    at = rel(p()); path.addLine(to: at); i += 2
                case "H":
                    guard numbers.count > i else { return }
                    at.x = command.isLowercase ? at.x + numbers[i] : numbers[i]; path.addLine(to: at); i += 1
                case "V":
                    guard numbers.count > i else { return }
                    at.y = command.isLowercase ? at.y + numbers[i] : numbers[i]; path.addLine(to: at); i += 1
                case "C":
                    guard numbers.count >= i + 6 else { return }
                    let a = rel(p()), b = rel(p(2)), c = rel(p(4))
                    path.addCurve(to: c, control1: a, control2: b); at = c; i += 6
                case "Q":
                    guard numbers.count >= i + 4 else { return }
                    let a = rel(p()), b = rel(p(2))
                    path.addQuadCurve(to: b, control: a); at = b; i += 4
                case "A":
                    guard numbers.count >= i + 7 else { return }
                    let end = rel(CGPoint(x: numbers[i + 5], y: numbers[i + 6]))
                    arc(path, from: at, to: end, radius: numbers[i], large: numbers[i + 3] != 0, sweep: numbers[i + 4] != 0); at = end; i += 7
                default:
                    path.closeSubpath(); at = start; return
                }
                first = false
            } while i < numbers.count
        }
        var word = "", began = false
        func endNumber() { if let v = Double(word) { numbers.append(CGFloat(v)) }; word = "" }
        for ch in text {
            if ch.isLetter && ch != "e" {
                endNumber()
                if began { run() }
                (numbers, command, began) = ([], ch, true)
            } else if ch == "-" && !word.isEmpty && word.last != "e" { endNumber(); word = "-" }
            else if ch == "." && word.contains(".") && !word.contains("e") { endNumber(); word = "." }
            else if ch.isNumber || ch == "-" || ch == "." || ch == "e" { word.append(ch) }
            else { endNumber() }
        }
        endNumber()
        if began { run() }
        return path
    }

    /// Round arcs only, which is all the drawings use.
    private static func arc(_ path: CGMutablePath, from a: CGPoint, to b: CGPoint, radius: CGFloat, large: Bool, sweep: Bool) {
        let dx = b.x - a.x, dy = b.y - a.y, d = hypot(dx, dy)
        guard d > 0 else { return }
        let r = max(radius, d / 2), h = (r * r - d * d / 4).squareRoot() * (large == sweep ? -1 : 1)
        let c = CGPoint(x: (a.x + b.x) / 2 - dy / d * h, y: (a.y + b.y) / 2 + dx / d * h)
        path.addArc(center: c, radius: r, startAngle: atan2(a.y - c.y, a.x - c.x), endAngle: atan2(b.y - c.y, b.x - c.x), clockwise: !sweep)
    }
}

/// The app's own line drawings, all on a square of 24.
enum Glyph: String {
    case atlas = "M3 6.2 9 4 15 6.2 21 4V17.8L15 20 9 17.8 3 20ZM9 4V17.8M15 6.2V20"
    case discover = "M12 21V3M12 5H19L21.5 7.5 19 10H12M12 11H5L2.5 13.5 5 16H12"
    case compare = "M4 20C4 13 10 14 10 8V4M20 20C20 13 14 14 14 8V4"
    case saved = "M6 3.5H18V21L12 16.4 6 21Z"
    case search = "M17 10.5A6.5 6.5 0 1 1 4 10.5A6.5 6.5 0 1 1 17 10.5M15.5 15.5 21 21"
    case layers = "M12 3 21.5 8 12 13 2.5 8ZM2.5 12.4 12 17.4 21.500 12.4M2.5 16.8 12 21.800 21.5 16.8"
    case locate = "M20.5 3.5 3.5 10.6 10.7 13.3 13.4 20.5Z"
    case back = "M15 4 7 12 15 20"
    case next = "M9 4 17 12 9 20"
    case close = "M5 5 19 19M19 5 5 19"
    case share = "M12 15V3M7.5 7 12 2.8 16.5 7M5 11.5V21H19V11.5"
    case swap = "M4 8H19M15 4 19.3 8 15 12M20 16H5M9 12 4.7 16 9 20"
    case person = "M16.2 8A4.2 4.2 0 1 1 7.8 8A4.2 4.2 0 1 1 16.2 8M4 21C4.6 16.4 7.7 14 12 14C16.3 14 19.4 16.4 20 21"
    case up = "M12 21V4M5 11 12 3.7 19 11"
    case down = "M5 9 12 16 19 9"
    case mountain = "M2 20 9 7 13.5 15 16 11 22 20Z"
    case list = "M8 6H21M8 12H21M8 18H21M3.5 6H4M3.5 12H4M3.5 18H4"
    case plus = "M12 4V20M4 12H20"
    case check = "M4 12.5 9.5 18 20 6.5"
    case dice = "M4 4H20V20H4ZM8.4 8.5H8.6M15.4 15.5H15.6M12 12H12.1"
    case tunnel = "M3 20V12A9 9 0 0 1 21 12V20M7.5 20V13A4.5 4.5 0 0 1 16.500 13V20M12 13V14.5M12 17.5V19"
    case bridge = "M2 17H22M2 12C7 12 7 5 7 5V20M22 12C17 12 17 5 17 5V20M7 5C7 14 17 14 17 5"
    case river = "M3 8C6 5 9 11 12 8C15 5 18 5 21 8M3 14C6 11 9 17 12 14C15 11 18 11 21 14"
    case tree = "M12 21V16M12 3 18 11H15L19 16H5L9 11H6Z"
    case settings = "M10.0 5.4 10.4 2.8 13.6 2.8 14.0 5.4 15.2 5.9 17.4 4.4 19.6 6.6 18.1 8.8 18.6 10.0 21.2 10.4 21.2 13.6 18.6 14.0 18.1 15.2 19.6 17.4 17.4 19.6 15.2 18.1 14.0 18.6 13.6 21.2 10.4 21.2 10.0 18.6 8.8 18.1 6.6 19.6 4.4 17.4 5.9 15.2 5.4 14.0 2.8 13.6 2.8 10.4 5.4 10.0 5.9 8.8 4.4 6.6 6.6 4.4 8.8 5.9ZM15 12A3 3 0 1 1 9 12A3 3 0 1 1 15 12"
    case clock = "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M12 7V12.5L15.5 14.5"
}

struct GlyphShape: Shape {
    let glyph: Glyph
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        return Path(Drawn.path(glyph.rawValue)).applying(CGAffineTransform(translationX: rect.midX - 12 * s, y: rect.midY - 12 * s).scaledBy(x: s, y: s))
    }
}

struct Icon: View {
    let glyph: Glyph
    var size: CGFloat = 22
    var isFilled = false
    @ScaledMetric(relativeTo: .body) private var grow: CGFloat = 1
    init(_ glyph: Glyph, size: CGFloat = 22, isFilled: Bool = false) { self.glyph = glyph; self.size = size; self.isFilled = isFilled }

    var body: some View {
        let s = size * min(grow, 1.5)
        GlyphShape(glyph: glyph)
            .stroke(style: StrokeStyle(lineWidth: 2 * s / 24, lineCap: .round, lineJoin: .round))
            .background { if isFilled { GlyphShape(glyph: glyph).fill() } }
            .frame(width: s, height: s)
            .accessibilityHidden(true)
    }
}

/// A drawing with its name under it, so that nobody has to guess what it does.
struct NamedIcon: View {
    let glyph: Glyph, name: String
    var isFilled = false
    init(_ glyph: Glyph, _ name: String, isFilled: Bool = false) { self.glyph = glyph; self.name = name; self.isFilled = isFilled }
    var body: some View {
        VStack(spacing: 3) {
            Icon(glyph, size: 21, isFilled: isFilled)
            Text(name).font(.fixedSign(11, .semibold)).lineLimit(1).fixedSize()
        }
        .frame(minWidth: 48, minHeight: 46).contentShape(.rect)
    }
}
