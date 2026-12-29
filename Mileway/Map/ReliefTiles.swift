import CoreGraphics
import Foundation
import ImageIO
import MapLibre
import UniformTypeIdentifiers

/// Draws the hills for close-up views on the phone. The map asks for pictures at an address that does not exist on
/// the internet; this class answers, and only the raw heights come from outside.
final class ReliefTiles: URLProtocol, @unchecked Sendable {
    static let host = "relief.invalid"
    static let template = "https://relief.invalid/{z}/{x}/{y}.jpg"
    private var work: Task<Void, Never>?

    /// Call once, before the first map appears.
    static func connect() {
        let c = URLSessionConfiguration.default
        c.protocolClasses = [ReliefTiles.self]
        c.httpCookieStorage = nil
        MLNNetworkConfiguration.sharedManager.sessionConfiguration = c
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == host }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    /// The map may stop asking at any moment. Answers go out on the thread that asked, and not after it has stopped.
    private var asker: Thread?
    private var hasStopped = false

    override func startLoading() {
        guard let url = request.url, case let p = url.deletingPathExtension().pathComponents, p.count == 4, let z = Int(p[1]), let x = Int(p[2]), let y = Int(p[3]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        asker = Thread.current
        work = Task.detached(priority: .userInitiated) { [self] in
            let answer: Answer
            do {
                let picture = try await Hills.picture(HeightTile(z: z, x: x, y: y))
                answer = Answer(url: url, picture: picture, error: nil)
            } catch { answer = Answer(url: url, picture: nil, error: error) }
            guard !Task.isCancelled else { return }
            hand(over: answer)
        }
    }

    private func hand(over answer: Answer) {
        guard let asker else { return }
        perform(#selector(finish(_:)), on: asker, with: answer, waitUntilDone: false)
    }

    @objc private func finish(_ answer: Answer) {
        guard !hasStopped else { return }
        if let picture = answer.picture {
            let reply = HTTPURLResponse(url: answer.url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "image/jpeg", "Cache-Control": "max-age=2592000", "Content-Length": "\(picture.count)"])!
            client?.urlProtocol(self, didReceive: reply, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: picture)
            client?.urlProtocolDidFinishLoading(self)
        } else if !(answer.error is CancellationError) {
            client?.urlProtocol(self, didFailWithError: answer.error ?? URLError(.unknown))
        }
    }

    override func stopLoading() { hasStopped = true; work?.cancel() }

    private final class Answer: NSObject {
        let url: URL, picture: Data?, error: Error?
        init(url: URL, picture: Data?, error: Error?) { (self.url, self.picture, self.error) = (url, picture, error) }
    }
}

struct HeightTile: Hashable, Sendable {
    let z: Int, x: Int, y: Int
    func neighbor(_ dx: Int, _ dy: Int) -> HeightTile? {
        let n = 1 << z
        guard y + dy >= 0, y + dy < n else { return nil }
        return HeightTile(z: z, x: ((x + dx) % n + n) % n, y: y + dy)
    }
    var latitude: Double {
        let down: Double = (Double(y) + 0.5) / Double(1 << z)
        let turn: Double = Double.pi * (1.0 - 2.0 * down)
        return atan(sinh(turn)) * 180.0 / Double.pi
    }
}

/// Raw heights from the open Terrain Tiles on AWS. Each square is kept after the first time, so places you have
/// looked at once also work without a connection.
actor Heights {
    static let shared = Heights()
    private let folder: URL
    private let session: URLSession
    private var loading: [HeightTile: Task<[Float], Error>] = [:]
    private var recent: [(HeightTile, [Float])] = []

    init() {
        folder = URL.cachesDirectory.appending(path: "heights", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let c = URLSessionConfiguration.ephemeral
        c.httpMaximumConnectionsPerHost = 8
        c.timeoutIntervalForRequest = 20
        c.httpCookieStorage = nil
        session = URLSession(configuration: c)
    }

    /// Meters above the sea, 256 by 256, north first.
    func meters(_ tile: HeightTile) async throws -> [Float] {
        if let i = recent.firstIndex(where: { $0.0 == tile }) { return recent[i].1 }
        if let task = loading[tile] { return try await task.value }
        let file = folder.appending(path: "\(tile.z)-\(tile.x)-\(tile.y).png")
        let task = Task.detached { [session] in
            if let saved = try? Data(contentsOf: file), let m = autoreleasepool(invoking: { Self.decode(saved) }) { return m }
            guard await !Settings.staysOffline else { throw URLError(.notConnectedToInternet) }
            let url = URL(string: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/\(tile.z)/\(tile.x)/\(tile.y).png")!
            let (data, answer) = try await session.data(from: url)
            guard (answer as? HTTPURLResponse)?.statusCode == 200, let m = autoreleasepool(invoking: { Self.decode(data) }) else { throw URLError(.badServerResponse) }
            try? data.write(to: file, options: .atomic)
            return m
        }
        loading[tile] = task
        defer { loading[tile] = nil }
        let m = try await task.value
        recent.append((tile, m))
        if recent.count > 140 { recent.removeFirst(recent.count - 140) }
        return m
    }

    private static func decode(_ data: Data) -> [Float]? {
        let size = 256
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil), image.width == size, image.height == size else { return nil }
        // Drawn in the picture's own colors, so the numbers in it stay the same.
        var px = [UInt8](repeating: 0, count: size * size * 4)
        let space = image.colorSpace?.model == .rgb ? image.colorSpace! : CGColorSpaceCreateDeviceRGB()
        let ok = px.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            c.interpolationQuality = .none
            c.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        guard ok else { return nil }
        var m = [Float](repeating: 0, count: size * size)
        for i in 0..<size * size { m[i] = max(0, Float(px[i * 4]) * 256 + Float(px[i * 4 + 1]) + Float(px[i * 4 + 2]) / 256 - 32768) }
        return m
    }
}

/// Hills printed in one green ink. The same arithmetic made the hills that ship with the app (scripts/data/relief.py).
enum Hills {
    static let edge = 24

    static func picture(_ tile: HeightTile) async throws -> Data {
        let (h, side) = try await withEdge(tile)
        try Task.checkCancellation()
        let mpp = 40_075_016.7 * cos(tile.latitude * .pi / 180) / (256 * pow(2, Double(tile.z)))
        let ink = Self.ink(h, side: side, metersPerPixel: Float(mpp), stretch: Float(min(max(1.9 * pow(2, Double(8 - tile.z) * 0.62), 0.75), 16)), blur: 0.5)
        var px = [UInt8](repeating: 255, count: 256 * 256 * 4)
        for y in 0..<256 {
            for x in 0..<256 {
                let i = ink[(y + edge) * side + x + edge], o = (y * 256 + x) * 4
                px[o] = UInt8(255 - (255 - 22) * i)
                px[o + 1] = UInt8(255 - (255 - 88) * i)
                px[o + 2] = UInt8(255 - (255 - 68) * i)
            }
        }
        let data = NSMutableData()
        guard let provider = CGDataProvider(data: Data(px) as CFData),
              let image = CGImage(width: 256, height: 256, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 1024, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let out = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { throw URLError(.cannotDecodeContentData) }
        CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(out) else { throw URLError(.cannotDecodeContentData) }
        return data as Data
    }

    /// The square with a strip of each neighbor, so that the shading has no seams.
    static func withEdge(_ tile: HeightTile) async throws -> ([Float], Int) {
        let size = 256, side = size + 2 * edge
        var parts: [Int: [Float]] = [:]
        try await withThrowingTaskGroup(of: (Int, [Float]?).self) { group in
            for dy in -1...1 { for dx in -1...1 {
                guard let t = tile.neighbor(dx, dy) else { continue }
                let key = (dy + 1) * 3 + dx + 1
                group.addTask { key == 4 ? (key, try await Heights.shared.meters(t)) : (key, try? await Heights.shared.meters(t)) }
            } }
            for try await (key, m) in group { parts[key] = m }
        }
        try Task.checkCancellation()
        guard let middle = parts[4] else { throw URLError(.cannotDecodeContentData) }
        var h = [Float](repeating: 0, count: side * side)
        for y in 0..<side {
            let ty = y - edge, row = ty < 0 ? 0 : ty >= size ? 2 : 1
            for x in 0..<side {
                let tx = x - edge, column = tx < 0 ? 0 : tx >= size ? 2 : 1
                if let t = parts[row * 3 + column] { h[y * side + x] = t[((ty + size) % size) * size + (tx + size) % size] }
                else { h[y * side + x] = middle[min(max(ty, 0), size - 1) * size + min(max(tx, 0), size - 1)] }
            }
        }
        return (h, side)
    }

    /// How much ink goes on each spot, 0 to 1.
    static func ink(_ h: [Float], side: Int, metersPerPixel: Float, stretch: Float, blur: Float) -> [Float] {
        var shade = light(h, side: side, metersPerPixel: metersPerPixel, stretch: stretch, parts: [(0.7 * blur, 1, 0.58), (4 * blur, 1.5, 0.34), (14 * blur, 2.2, 0.22)])
        for i in shade.indices {
            let s = shade[i]
            let height: Float = 0.05 * min(h[i] / 3000, 1), dark: Float = s < 0 ? 1 - exp(s * 1.55) : -s * 0.35
            let ink: Float = 0.045 + height + dark
            shade[i] = min(max(ink, 0), 0.86)
        }
        return shade
    }

    /// Light from the northwest at several sizes of detail: how much to smooth, how much to stretch, and its share.
    static func light(_ h: [Float], side: Int, metersPerPixel: Float, stretch: Float, parts: [(Float, Float, Float)]) -> [Float] {
        var shade = [Float](repeating: 0, count: side * side)
        for (sigma, more, share) in parts {
            let s = smooth(h, side: side, sigma: sigma), k = stretch * more / metersPerPixel
            s.withUnsafeBufferPointer { s in
                for y in 0..<side {
                    let above = max(y - 1, 0), below = min(y + 1, side - 1)
                    let up = above * side, down = below * side, dy = Float(below - above)
                    for x in 0..<side {
                        let l = max(x - 1, 0), r = min(x + 1, side - 1)
                        let gx: Float = (s[y * side + r] - s[y * side + l]) / Float(r - l) * k, gy: Float = (s[down + x] - s[up + x]) / dy * k
                        let steep: Float = (gx * gx + gy * gy + 1).squareRoot(), lit: Float = (gx * 0.5 + gy * 0.5 + 0.70711) / steep
                        shade[y * side + x] += share * (lit - 0.70711)
                    }
                }
            }
        }
        return shade
    }

    private static func smooth(_ h: [Float], side: Int, sigma: Float) -> [Float] {
        guard sigma > 0.4 else { return h }
        let reach = Int((sigma * 2.6).rounded(.up))
        let wide: Float = 2 * sigma * sigma
        var k: [Float] = (-reach...reach).map { (i: Int) -> Float in exp(-Float(i * i) / wide) }
        let sum = k.reduce(0, +)
        k = k.map { (v: Float) -> Float in v / sum }
        var a = [Float](repeating: 0, count: h.count), b = a
        for y in 0..<side { for x in 0..<side {
            var v: Float = 0
            for i in -reach...reach { v += k[i + reach] * h[y * side + min(max(x + i, 0), side - 1)] }
            a[y * side + x] = v
        } }
        for y in 0..<side { for x in 0..<side {
            var v: Float = 0
            for i in -reach...reach { v += k[i + reach] * a[min(max(y + i, 0), side - 1) * side + x] }
            b[y * side + x] = v
        } }
        return b
    }
}
