import MilewayKit
import SwiftUI

/// Draws the sign of any road. The same drawing is used in the app, on the map and on posters.
/// Outlines come from the OpenStreetMap Americana project (public domain dedication).
enum SignArt {
    private static let blue = UIColor(Color(hex: 0x003F87)).cgColor, red = UIColor(Color(hex: 0xAF1E2D)).cgColor
    private static let black = UIColor(Color(hex: 0x17191A)).cgColor, white = UIColor.white.cgColor
    private static let brown = UIColor(Color(hex: 0x6A3B1C)).cgColor, green = UIColor(Color(hex: 0x006747)).cgColor

    private struct Shield { let width: CGFloat; let body: CGPath; let top: CGPath?; let line: CGPath }
    private static let interstate2 = Shield(
        width: 19.966,
        body: Drawn.path("M19.467 7.728C19.467 13.477 15.402 18.278 9.983 19.424C4.564 18.278 .499 13.477 .499 7.728C.499 6.666 .687 5.473 .948 4.493H19.018C19.278 5.473 19.467 6.666 19.467 7.728Z"),
        top: Drawn.path("M.948 4.493C1.358 3.168 2.032 1.694 2.836 .607C3.944 .915 5.11 1.08 6.315 1.08C7.589 1.08 8.819 .896 9.983 .553C11.146 .896 12.377 1.08 13.651 1.08C14.855 1.08 16.022 .915 17.129 .607C17.934 1.694 18.608 3.168 19.018 4.493Z"),
        line: Drawn.path("M19.467 7.728C19.467 13.477 15.402 18.278 9.983 19.424C4.564 18.278 .499 13.477 .499 7.728C.499 6.666 .638 5.636 .898 4.656C1.308 3.331 2.032 1.694 2.836 .607C3.944 .915 5.11 1.08 6.315 1.08C7.589 1.08 8.819 .896 9.983 .553C11.146 .896 12.377 1.08 13.651 1.08C14.855 1.08 16.022 .915 17.129 .607C17.934 1.694 18.658 3.331 19.068 4.656C19.328 5.636 19.467 6.666 19.467 7.728Z"))
    private static let interstate3 = Shield(
        width: 24.966,
        body: Drawn.path("M24.467 4.499C24.505 4.914 24.454 5.491 24.454 5.916C24.454 12.872 19.229 18.61 12.483 19.429C5.737 18.61 .512 12.872 .512 5.916C.512 5.491 .461 4.914 .499 4.499Z"),
        top: Drawn.path("M.499 4.499C.66 3.233 1.109 1.769 1.583 .634C3.277 1.094 5.057 1.339 6.893 1.339C8.832 1.339 10.707 1.066 12.484 .555C14.262 1.066 16.137 1.339 18.076 1.339C19.912 1.339 21.692 1.094 23.386 .634C23.86 1.769 24.306 3.233 24.467 4.499Z"),
        line: Drawn.path("M24.454 5.916C24.454 12.872 19.229 18.61 12.483 19.429C5.737 18.61 .512 12.872 .512 5.916C.512 5.491 .531 5.072 .569 4.657C.73 3.391 1.109 1.769 1.583 .634C3.277 1.094 5.057 1.339 6.893 1.339C8.832 1.339 10.707 1.066 12.484 .555C14.262 1.066 16.137 1.339 18.076 1.339C19.912 1.339 21.692 1.094 23.386 .634C23.86 1.769 24.236 3.391 24.397 4.657C24.435 5.072 24.454 5.491 24.454 5.916Z"))
    private static let us2 = Drawn.path("M10 .5C10.772 1.158 11.773 1.555 12.866 1.555C13.96 1.555 14.961 1.158 15.732 .5L19.5 4.267C18.806 5.253 18.399 6.454 18.399 7.75C18.399 8.683 18.61 9.566 18.986 10.355C19.311 11.037 19.5 11.815 19.5 12.621C19.5 15.516 17.153 17.862 14.258 17.862H13.436C12.049 17.862 10.811 18.501 10 19.5C9.189 18.501 7.951 17.862 6.564 17.862H5.741C2.846 17.862 .5 15.516 .5 12.621C.5 11.815 .688 11.037 1.013 10.355C1.39 9.566 1.6 8.683 1.6 7.75C1.6 6.454 1.193 5.253 .5 4.267L4.267 .5C5.039 1.158 6.04 1.555 7.133 1.555C8.227 1.555 9.228 1.158 10 .5Z")
    private static let us3 = Drawn.path("M12.5 .5C11.306 1.236 9.898 1.661 8.39 1.661C6.883 1.661 5.475 1.236 4.281 .5L.5 4.267C1.196 5.253 1.604 6.454 1.604 7.75C1.604 8.686 1.392 9.572 1.012 10.363C.684 11.047 .5 11.813 .5 12.621C.5 15.516 2.855 17.862 5.76 17.862H9.052C10.444 17.862 11.686 18.501 12.5 19.5C13.314 18.501 14.556 17.862 15.948 17.862H19.24C22.145 17.862 24.5 15.516 24.5 12.621C24.5 11.813 24.316 11.047 23.988 10.363C23.608 9.572 23.396 8.686 23.396 7.75C23.396 6.454 23.804 5.253 24.5 4.267L20.719 .5C19.525 1.236 18.117 1.661 16.61 1.661C15.102 1.661 13.694 1.236 12.5 .5Z")
    private static let spade = Drawn.path("M10 .7C12.4 2.6 15.2 4.4 17.4 6.6C19.4 8.700 19.8 11.4 18.8 13.8C17.6 16.8 14.4 18.8 10 19.4C5.6 18.8 2.4 16.8 1.2 13.8C.2 11.4 .6 8.7 2.6 6.6C4.8 4.4 7.6 2.6 10 .7Z")

    private static let circles: Set<String> = ["DE", "IA", "KY", "MS", "NJ"]

    /// Width for a height of 1.
    static func shape(_ sign: RoadSign) -> CGFloat {
        let long = sign.text.count > 2
        switch sign.family {
        case "i": return (long ? 24.966 : 19.966) / 19.967
        case "us": return long ? 1.25 : 1
        case "hist": return 1.12
        case "name": return max(1.02, 0.34 + CGFloat(sign.text.count) * 0.31)
        case "CA": return 1
        case "CO": return 1
        default: return circles.contains(sign.family) ? 1 : (long ? 1.3 : 1.1)
        }
    }

    /// Draws into a box of the given height, with the origin at the top left.
    static func draw(_ sign: RoadSign, height: CGFloat, in c: CGContext) {
        let k = height / 20, w = shape(sign) * 20
        c.saveGState()
        c.scaleBy(x: k, y: k)
        func fill(_ p: CGPath, _ color: CGColor) { c.addPath(p); c.setFillColor(color); c.fillPath() }
        func stroke(_ p: CGPath, _ color: CGColor, _ width: CGFloat) { c.addPath(p); c.setStrokeColor(color); c.setLineWidth(width); c.setLineJoin(.round); c.strokePath() }
        func plate(_ inset: CGFloat = 0.6, _ radius: CGFloat = 2.6) -> CGPath { CGPath(roundedRect: CGRect(x: inset, y: inset, width: w - 2 * inset, height: 20 - 2 * inset), cornerWidth: radius, cornerHeight: radius, transform: nil) }
        switch sign.family {
        case "i":
            let s = sign.text.count > 2 ? interstate3 : interstate2
            fill(s.body, blue)
            if let top = s.top { fill(top, red) }
            stroke(s.line, white, 1)
            stroke(CGPath(rect: CGRect(x: sign.text.count > 2 ? 0.6 : 0.95, y: 4.5, width: w - (sign.text.count > 2 ? 1.2 : 1.9), height: 0), transform: nil), white, 1)
            number(sign.text, x: w / 2, base: 15.4, size: sign.text.count > 2 ? 11 : 11.8, most: sign.text.count > 2 ? 18.4 : 15.2, .white, c)
        case "us":
            let p = sign.text.count > 2 ? us3 : us2
            fill(p, white)
            stroke(p, black, 1)
            number(sign.text, x: w / 2, base: 14.2, size: 11.6, most: w - 5.6, UIColor(cgColor: black), c)
        case "hist":
            var t = CGAffineTransform(scaleX: w / 25, y: 1)
            let p = us3.copy(using: &t)!
            fill(p, brown)
            stroke(p, white, 1)
            number("ROUTE", x: w / 2, base: 7.4, size: 4, most: w - 8, .white, c)
            number(sign.text, x: w / 2, base: 15.4, size: 10.4, most: w - 7, .white, c)
        case "CA":
            fill(spade, green)
            stroke(spade, white, 1)
            number(sign.text, x: w / 2, base: 15.2, size: sign.text.count > 2 ? 8.6 : 10.4, most: 14.4, .white, c)
        case "CO":
            fill(plate(0.5, 1.8), white)
            c.saveGState()
            c.addPath(plate(0.5, 1.8)); c.clip()
            fill(CGPath(rect: CGRect(x: 0, y: 0, width: 20, height: 3.4), transform: nil), blue)
            fill(CGPath(rect: CGRect(x: 0, y: 6, width: 20, height: 2.9), transform: nil), blue)
            c.restoreGState()
            fill(CGPath(ellipseIn: CGRect(x: 6.3, y: 3.3, width: 3, height: 3), transform: nil), UIColor(Look.yellow).cgColor)
            stroke(Drawn.path("M10.2 6.5A3 3 0 1 1 10.2 3.1"), red, 1.7)
            stroke(plate(0.5, 1.8), black, 1)
            number(sign.text, x: 10, base: 17.3, size: 9.2, most: 15, UIColor(cgColor: black), c)
        case "name":
            fill(plate(), white)
            stroke(plate(), black, 1.2)
            number(sign.text, x: w / 2, base: 13.9, size: 10.8, most: w - 4.6, UIColor(cgColor: black), c)
        default:
            if circles.contains(sign.family) {
                fill(plate(0.2, 2), black)
                fill(CGPath(ellipseIn: CGRect(x: 1.5, y: 1.5, width: 17, height: 17), transform: nil), white)
                number(sign.text, x: 10, base: 13.9, size: sign.text.count > 2 ? 9.6 : 11.4, most: 13.6, UIColor(cgColor: black), c)
            } else {
                fill(plate(), white)
                stroke(plate(), black, 1.2)
                number(sign.family, x: w / 2, base: 7, size: 5, most: w - 6, UIColor(cgColor: black), c)
                number(sign.text, x: w / 2, base: 16.6, size: 11.4, most: w - 4.4, UIColor(cgColor: black), c)
            }
        }
        c.restoreGState()
    }

    private static func number(_ text: String, x: CGFloat, base: CGFloat, size: CGFloat, most: CGFloat, _ color: UIColor, _ c: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: UIFont.sign(size, .bold), .foregroundColor: color, .kern: -0.02 * size]))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)), squeeze = min(1, most / max(width, 1))
        c.saveGState()
        c.translateBy(x: x - width * squeeze / 2, y: base)
        c.scaleBy(x: squeeze, y: -1)
        c.textMatrix = .identity
        c.textPosition = .zero
        CTLineDraw(line, c)
        c.restoreGState()
    }

    /// A picture for the map, with a thin white edge so signs stand apart from the roads.
    static func picture(_ sign: RoadSign, height: CGFloat, scale: CGFloat = 3) -> UIImage {
        let edge: CGFloat = 1.2, size = CGSize(width: (height * shape(sign) + 2 * edge).rounded(.up), height: height + 2 * edge)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { r in
            let c = r.cgContext
            c.translateBy(x: (size.width - height * shape(sign)) / 2, y: edge)
            draw(sign, height: height, in: c)
        }
    }
}

/// A road's sign.
struct SignView: View {
    let sign: RoadSign
    var height: CGFloat = 32
    init(_ sign: RoadSign, height: CGFloat = 32) { self.sign = sign; self.height = height }
    init(_ road: Road, height: CGFloat = 32) { sign = road.sign; self.height = height }

    var body: some View {
        Canvas { context, _ in context.withCGContext { SignArt.draw(sign, height: height, in: $0) } }
            .frame(width: height * SignArt.shape(sign), height: height)
            .accessibilityHidden(true)
    }
}

/// The yellow diamond that means "you are here".
struct HereMark: View {
    var size: CGFloat = 30
    var turn: Double = 0
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.14).fill(Look.yellow)
                .overlay { RoundedRectangle(cornerRadius: size * 0.1).strokeBorder(Color(hex: 0x17191A), lineWidth: size * 0.05).padding(size * 0.05) }
                .frame(width: size * 0.74, height: size * 0.74).rotationEffect(.degrees(45))
            GlyphShape(glyph: .up).stroke(Color(hex: 0x17191A), style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.5, height: size * 0.5).rotationEffect(.degrees(turn))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A green mileage sign: where the road goes and how far it is.
struct GreenSign<Content: View>: View {
    var corner: CGFloat = 12
    @ViewBuilder let content: Content
    var body: some View {
        content
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Look.green, in: .rect(cornerRadius: corner))
            .overlay { RoundedRectangle(cornerRadius: corner - 3).strokeBorder(.white, lineWidth: 2).padding(3) }
    }
}
