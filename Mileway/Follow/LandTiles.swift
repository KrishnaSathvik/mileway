import Foundation
import Metal
import MilewayKit
import simd

/// Flat map meters at the equator, which keep neighboring squares of land in line.
enum Flat {
    static let world = 40_075_016.7
    static func point(_ c: Coordinate) -> SIMD2<Double> {
        let y = 0.5 - log(tan(.pi / 4 + c.lat * .pi / 360)) / (2 * .pi)
        return SIMD2((c.lon + 180) / 360 * world, y * world)
    }
    static func latitude(_ z: Double) -> Double { atan(sinh(.pi * (1 - 2 * z / world))) }
    /// How much longer a mile is on this flat map than on the ground.
    static func stretch(_ z: Double) -> Double { 1 / cos(latitude(z)) }
}

/// One square of land, ready to draw.
final class LandTile: @unchecked Sendable {
    static let nearZoom = 12, farZoom = 10, nearAcross = 96, farAcross = 64
    /// Mountains are drawn a little taller than they are, as on a relief map.
    static let taller = 1.6

    let tile: HeightTile
    let corner: SIMD2<Double>, size: Double
    let heights: MTLBuffer
    let shade: MTLTexture
    let feet: SIMD2<Float>
    private let raw: [Float]
    var isFar: Bool { tile.z == Self.farZoom }

    private init(tile: HeightTile, heights: MTLBuffer, shade: MTLTexture, raw: [Float]) {
        self.tile = tile
        size = Flat.world / Double(1 << tile.z)
        corner = SIMD2(Double(tile.x), Double(tile.y)) * size
        self.heights = heights
        self.shade = shade
        self.raw = raw
        func feet(_ z: Double) -> Float { Float(3.28084 / (Self.taller * Flat.stretch(z))) }
        self.feet = SIMD2(feet(corner.y), feet(corner.y + size))
    }

    static func make(_ tile: HeightTile, device: MTLDevice) async throws -> LandTile {
        let edge = Hills.edge, side = 256 + 2 * edge, across = tile.z == farZoom ? farAcross : nearAcross
        let h = try await Hills.withEdge(tile).0
        try Task.checkCancellation()
        let size = Flat.world / Double(1 << tile.z), top = Double(tile.y) * size
        let ground = size / 256 / Flat.stretch(top + size / 2)
        let light = Hills.light(h, side: side, metersPerPixel: Float(ground), stretch: tile.z == farZoom ? 1.9 : 1.5, parts: [(0.35, 1, 0.62), (2, 1.4, 0.34), (7, 2, 0.2)])
        var ink = [UInt8](repeating: 0, count: 256 * 256)
        for y in 0..<256 { for x in 0..<256 {
            let s = light[(y + edge) * side + x + edge]
            let dark: Float = s < 0 ? 1 - exp(1.7 * s) : -0.45 * s
            let tone: Float = min(max(0.065 + dark, 0.01), 0.9)
            ink[y * 256 + x] = UInt8(tone * 255)
        } }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: 256, height: 256, mipmapped: true)
        d.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: d), let buffer = device.makeBuffer(length: (across + 1) * (across + 1) * 4, options: .storageModeShared) else { throw URLError(.cannotDecodeContentData) }
        var level = 0, now = ink, w = 256
        while w >= 1 {
            now.withUnsafeBytes { texture.replace(region: MTLRegionMake2D(0, 0, w, w), mipmapLevel: level, withBytes: $0.baseAddress!, bytesPerRow: w) }
            guard w > 1 else { break }
            let half = w / 2
            var next = [UInt8](repeating: 0, count: half * half)
            for y in 0..<half { for x in 0..<half {
                let one = 2 * y * w + 2 * x, two = one + w
                let upper = Int(now[one]) + Int(now[one + 1]), lower = Int(now[two]) + Int(now[two + 1])
                next[y * half + x] = UInt8((upper + lower) / 4)
            } }
            (now, w, level) = (next, half, level + 1)
        }
        let p = buffer.contents().bindMemory(to: Float.self, capacity: (across + 1) * (across + 1))
        for j in 0...across {
            let k = Float(taller * Flat.stretch(top + size * Double(j) / Double(across)))
            for i in 0...across { p[j * (across + 1) + i] = Self.at(h, side, Float(i) * 256 / Float(across), Float(j) * 256 / Float(across)) * k }
        }
        return LandTile(tile: tile, heights: buffer, shade: texture, raw: h)
    }

    /// Between the four nearest heights. x and y run from 0 to 256 over the square.
    private static func at(_ h: [Float], _ side: Int, _ x: Float, _ y: Float) -> Float {
        let a = x - 0.5 + Float(Hills.edge), b = y - 0.5 + Float(Hills.edge), i = Int(a), j = Int(b), s = a - Float(i), t = b - Float(j)
        return (h[j * side + i] * (1 - s) + h[j * side + i + 1] * s) * (1 - t) + (h[(j + 1) * side + i] * (1 - s) + h[(j + 1) * side + i + 1] * s) * t
    }

    /// Height as drawn at a spot inside the square.
    func height(_ p: SIMD2<Double>) -> Double {
        let q = (p - corner) / size * 256
        return Double(Self.at(raw, 256 + 2 * Hills.edge, Float(min(max(q.x, 0), 256)), Float(min(max(q.y, 0), 256)))) * Self.taller * Flat.stretch(p.y)
    }
}

/// Loads the land around the road ahead and lets go of what lies behind.
@MainActor final class Land {
    let device: MTLDevice
    private(set) var tiles: [HeightTile: LandTile] = [:]
    private var loading: [HeightTile: Task<Void, Never>] = [:]
    private var failed: [HeightTile: Date] = [:]
    /// Squares still being made, those no longer wanted included. At top speed on a slow connection they would pile up without a limit.
    private var running = 0
    /// Goes up each time a new square arrives.
    private(set) var version = 0
    private(set) var lastFailed = false

    init(device: MTLDevice) { self.device = device }

    /// - Parameters:
    ///   - spots: Places along the road ahead, the nearest first.
    func want(near spots: [SIMD2<Double>], around: Double) {
        var need: [HeightTile] = [], seen = Set<HeightTile>()
        func add(_ zoom: Int, _ p: SIMD2<Double>, _ reach: Double) {
            let n = 1 << zoom, s = Flat.world / Double(n)
            for y in Int((p.y - reach) / s)...Int((p.y + reach) / s) { for x in Int((p.x - reach) / s)...Int((p.x + reach) / s) {
                let t = HeightTile(z: zoom, x: x, y: min(max(y, 0), n - 1))
                if seen.insert(t).inserted { need.append(t) }
            } }
        }
        if let first = spots.first { add(LandTile.farZoom, first, 30_000) }
        for p in spots { add(LandTile.nearZoom, p, around) }
        for p in spots { add(LandTile.farZoom, p, 62_000) }
        let keep = Set(need)
        for (t, task) in loading where !keep.contains(t) { task.cancel(); loading[t] = nil }
        if tiles.count > 190 { for t in tiles.keys where !keep.contains(t) { tiles[t] = nil } }
        for t in need where tiles[t] == nil && loading[t] == nil && loading.count < 14 && running < 36 {
            if let f = failed[t], f.timeIntervalSinceNow > -6 { continue }
            let device = device
            running += 1
            loading[t] = Task { [weak self] in
                let work = Task.detached(priority: .userInitiated) { try await LandTile.make(t, device: device) }
                let made = try? await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
                guard let self else { return }
                running -= 1
                guard !Task.isCancelled else { return }
                loading[t] = nil
                if let made { tiles[t] = made; version += 1; lastFailed = false } else { failed[t] = .now; lastFailed = true }
            }
        }
    }

    func height(_ p: SIMD2<Double>) -> Double? {
        for z in [LandTile.nearZoom, LandTile.farZoom] {
            let s = Flat.world / Double(1 << z)
            if let t = tiles[HeightTile(z: z, x: Int(p.x / s), y: Int(p.y / s))] { return t.height(p) }
        }
        return nil
    }

    func stop() { for t in loading.values { t.cancel() }; loading = [:] }
}
