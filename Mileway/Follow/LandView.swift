import MetalKit
import MilewayKit
import SwiftUI

/// What the driving view tells the screen around it.
@MainActor @Observable final class LandReport {
    /// Where "you are here" sits on the screen, and where the next towns are.
    var here: CGPoint?
    var hereTurn = 0.0
    var labels: [(id: String, name: String, at: CGPoint, near: Double)] = []
    var isReady = false
    var isStuck = false
}

/// The road ahead with the land around it.
struct LandView: UIViewRepresentable {
    let road: Road, line: RoadLine
    let mile: Double
    let isBack: Bool
    /// 1 is a normal pace. The camera rises when it goes faster.
    let pace: Double
    let towns: [RoadDetail.Town]
    let report: LandReport
    @Environment(\.colorScheme) private var scheme

    func makeUIView(context: Context) -> LandMetalView { LandMetalView(line: line, total: road.miles, relief: road.highestFeet - road.lowestFeet, report: report) }
    func updateUIView(_ view: LandMetalView, context: Context) {
        view.isNight = scheme == .dark
        view.towns = towns
        view.pace = pace
        view.move(to: mile, isBack: isBack)
    }
    static func dismantleUIView(_ view: LandMetalView, coordinator: ()) { view.end() }
}

final class LandMetalView: MTKView, MTKViewDelegate {
    private struct Frame { var view = matrix_identity_float4x4, projection = matrix_identity_float4x4; var eye = SIMD4<Float>(), sky = SIMD4<Float>(), ink = SIMD4<Float>(), paper = SIMD4<Float>(), road = SIMD4<Float>(), edge = SIMD4<Float>(), paint = SIMD4<Float>(), fog = SIMD4<Float>(), extra = SIMD4<Float>() }
    private struct TileInfo { var place: SIMD4<Float>, feet: SIMD4<Float>, grid: SIMD4<Float> }
    private struct Ribbon { var width: Float, nearer: Float, dashed: Float, unused: Float = 0; var color: SIMD4<Float>; var shift: SIMD4<Float> }

    var isNight = false
    var towns: [RoadDetail.Town] = []
    var pace = 1.0
    private let line: RoadLine
    private let total: Double, relief: Double
    private let report: LandReport
    private let land: Land?
    private var queue: MTLCommandQueue?
    private var landState: MTLRenderPipelineState?, roadState: MTLRenderPipelineState?, depth: MTLDepthStencilState?
    private var nearIndex: MTLBuffer?, farIndex: MTLBuffer?
    private var mile = 0.0, isBack = false

    private var ribbon: (buffer: MTLBuffer, count: Int, origin: SIMD2<Double>, from: Double, to: Double, version: Int, isBack: Bool)?
    private var eye = SIMD3<Double>(), look = SIMD3<Double>(), hasEye = false
    private var heading = SIMD2(1.0, 0.0)
    private var lastTime = CACurrentMediaTime(), lastWant = 0.0, lastReport = 0.0

    init(line: RoadLine, total: Double, relief: Double, report: LandReport) {
        (self.line, self.total, self.relief, self.report) = (line, total, relief, report)
        let device = MTLCreateSystemDefaultDevice()
        land = device.map { Land(device: $0) }
        super.init(frame: .zero, device: device)
        delegate = self
        colorPixelFormat = .bgra8Unorm
        depthStencilPixelFormat = .depth32Float
        sampleCount = 4
        preferredFramesPerSecond = 60
        isUserInteractionEnabled = false
        guard let device else { report.isStuck = true; return }
        queue = device.makeCommandQueue()
        do {
            let library = try device.makeLibrary(source: LandShaders.source, options: nil)
            func state(_ v: String, _ f: String) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: v)
                d.fragmentFunction = library.makeFunction(name: f)
                d.colorAttachments[0].pixelFormat = colorPixelFormat
                d.depthAttachmentPixelFormat = depthStencilPixelFormat
                d.rasterSampleCount = sampleCount
                return try device.makeRenderPipelineState(descriptor: d)
            }
            landState = try state("landVertex", "landFragment")
            roadState = try state("roadVertex", "roadFragment")
        } catch {
            print("LAND", error)
            report.isStuck = true
        }
        let d = MTLDepthStencilDescriptor()
        d.depthCompareFunction = .lessEqual
        d.isDepthWriteEnabled = true
        depth = device.makeDepthStencilState(descriptor: d)
        nearIndex = Self.index(LandTile.nearAcross, device)
        farIndex = Self.index(LandTile.farAcross, device)
    }
    required init(coder: NSCoder) { fatalError("not used") }

    func end() { isPaused = true; land?.stop() }

    func move(to m: Double, isBack: Bool) {
        if isBack != self.isBack || abs(m - mile) > 12 { hasEye = false }
        (mile, self.isBack) = (m, isBack)
    }

    private static func index(_ n: Int, _ device: MTLDevice) -> MTLBuffer? {
        var ix: [UInt32] = []
        ix.reserveCapacity(n * n * 6)
        for j in 0..<n { for i in 0..<n {
            let k = UInt32(j * (n + 1) + i), w = UInt32(n + 1)
            ix += [k, k + w, k + 1, k + 1, k + w, k + w + 1]
        } }
        return device.makeBuffer(bytes: ix, length: ix.count * 4)
    }

    // MARK: Along the road

    private var way: Double { isBack ? -1 : 1 }
    /// A calm point: the road averaged over a mile or so. Past either end it goes on straight.
    private func calm(_ m: Double, _ wide: Double) -> SIMD2<Double> {
        var sum = SIMD2<Double>(), w = 0.0
        for i in -4...4 {
            let k = exp(-Double(i * i) / 6)
            sum += spot(m + Double(i) * wide / 3) * k
            w += k
        }
        return sum / w
    }
    private func spot(_ m: Double) -> SIMD2<Double> {
        if m >= 0 && m <= total { return Flat.point(line.point(at: m)) }
        let e = m < 0 ? 0 : total, over = m < 0 ? -m : m - total, inside = m < 0 ? min(3, total) : max(total - 3, 0)
        let a = Flat.point(line.point(at: e)), b = Flat.point(line.point(at: inside)), d = a - b, l = max(simd_length(d), 1)
        return a + d / l * over * 1609.344 * Flat.stretch(a.y)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let land, let queue, let landState, let roadState, let depth, bounds.width > 10 else { return }
        let time = CACurrentMediaTime(), dt = min(time - lastTime, 0.1)
        lastTime = time
        let here = spot(mile), k = Flat.stretch(here.y), up = 1 + 0.34 * log2(max(pace, 1))

        if time - lastWant > 0.25 {
            lastWant = time
            let reach = 18.0 * up
            land.want(near: stride(from: 0, through: reach, by: 4).map { spot(mile + way * $0) }, around: 9_500 * k)
        }
        // Camera: behind and above, looking down the road.
        let a = calm(mile - way * 2.2 * up, 0.8 * up), b = calm(mile + way * 5 * up, 1.4 * up)
        // On a very small loop both spots can be the same. Then it keeps looking the way it did.
        if simd_length(b - a) > 1 { heading = simd_normalize(b - a) }
        let d = heading
        let ground = land.height(here) ?? land.height(calm(mile, 1)) ?? 0
        let back = calm(mile, 0.5) - d * 4_200 * k * up
        let under = land.height(back) ?? ground
        let wantEye = SIMD3(back.x, max(ground + 2_300 * k * up, under + 800 * k), back.y)
        let wantLook = SIMD3(here.x + d.x * 6_500 * k * up, ground - 900 * k * up, here.y + d.y * 6_500 * k * up)
        if !hasEye { (eye, look, hasEye) = (wantEye, wantLook, true) } else {
            let s = 1 - exp(-dt * 3.2)
            eye.y += (wantEye.y - eye.y) * s
            look.y += (wantLook.y - look.y) * s
            let t = 1 - exp(-dt * 5)
            (eye.x, eye.z) = (eye.x + (wantEye.x - eye.x) * t, eye.z + (wantEye.z - eye.z) * t)
            (look.x, look.z) = (look.x + (wantLook.x - look.x) * t, look.z + (wantLook.z - look.z) * t)
        }

        let origin = SIMD2((eye.x / 1000).rounded() * 1000, (eye.z / 1000).rounded() * 1000)
        func local(_ p: SIMD3<Double>) -> SIMD3<Float> { SIMD3(Float(p.x - origin.x), Float(p.y), Float(p.z - origin.y)) }
        var f = Frame()
        f.view = Self.look(from: local(eye), to: local(look))
        f.projection = Self.lens(degrees: 46, aspect: Float(bounds.width / bounds.height), near: Float(60 * k), far: Float(170_000 * k))
        f.eye = SIMD4(local(eye), Float(k))
        func c(_ hex: UInt32) -> SIMD4<Float> { SIMD4(Float(hex >> 16 & 255) / 255, Float(hex >> 8 & 255) / 255, Float(hex & 255) / 255, 1) }
        let sky = isNight ? c(0x0A0D0C) : c(0x006747)
        f.sky = sky
        f.ink = isNight ? SIMD4(0.36, 0.78, 0.62, 1) : SIMD4(0.02, 0.27, 0.19, 1)
        f.paper = isNight ? SIMD4(0.055, 0.095, 0.08, 1) : SIMD4(1, 1, 1, 1)
        // Lines of equal height: closer together where the land is flat.
        let near = localRelief(land, here, k)
        f.fog = SIMD4(Float(26_000 * k * up), Float(95_000 * k * up), near < 500 ? 20 : near < 1400 ? 50 : 200, 0)
        f.extra = SIMD4(isNight ? 1 : 0, 0, 0, 0)
        clearColor = MTLClearColor(red: Double(sky.x), green: Double(sky.y), blue: Double(sky.z), alpha: 1)

        buildRibbon(land, up: up)
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = queue.makeCommandBuffer(), let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setDepthStencilState(depth)
        e.setRenderPipelineState(landState)
        e.setVertexBytes(&f, length: MemoryLayout<Frame>.stride, index: 2)
        e.setFragmentBytes(&f, length: MemoryLayout<Frame>.stride, index: 2)
        // Which small squares are ready, so the far land can leave them out.
        let small = Flat.world / Double(1 << LandTile.nearZoom), gx = Int(eye.x / small) - 16, gy = Int(eye.z / small) - 16
        var covered = [UInt8](repeating: 0, count: 1024)
        for t in land.tiles.keys where t.z == LandTile.nearZoom { let x = t.x - gx, y = t.y - gy; if x >= 0, x < 32, y >= 0, y < 32 { covered[y * 32 + x] = 1 } }
        e.setFragmentBytes(&covered, length: 1024, index: 3)
        let forward = SIMD2(look.x - eye.x, look.z - eye.z)
        for t in land.tiles.values {
            let mid = t.corner + SIMD2(t.size, t.size) / 2 - SIMD2(eye.x, eye.z)
            if simd_dot(mid, simd_normalize(forward)) < -t.size * 0.75 || simd_length(mid) > 175_000 * k { continue }
            var info = TileInfo(place: SIMD4(Float(t.corner.x - origin.x), Float(t.corner.y - origin.y), Float(t.size), t.isFar ? Float(60 * k) : 0), feet: SIMD4(t.feet.x, t.feet.y, t.isFar ? 1 : 0, 0),
                                grid: SIMD4(Float(t.corner.x / small - Double(gx)), Float(t.corner.y / small - Double(gy)), Float(t.size / small), 0))
            var across = UInt32(t.isFar ? LandTile.farAcross : LandTile.nearAcross)
            e.setVertexBuffer(t.heights, offset: 0, index: 0)
            e.setVertexBytes(&info, length: MemoryLayout<TileInfo>.stride, index: 1)
            e.setFragmentBytes(&info, length: MemoryLayout<TileInfo>.stride, index: 1)
            e.setVertexBytes(&across, length: 4, index: 3)
            e.setFragmentTexture(t.shade, index: 0)
            if let ix = t.isFar ? farIndex : nearIndex { e.drawIndexedPrimitives(type: .triangle, indexCount: Int(across * across * 6), indexType: .uint32, indexBuffer: ix, indexBufferOffset: 0) }
        }
        if let ribbon {
            e.setRenderPipelineState(roadState)
            e.setVertexBuffer(ribbon.buffer, offset: 0, index: 0)
            let shift = SIMD4(Float(ribbon.origin.x - origin.x), 0, Float(ribbon.origin.y - origin.y), 0)
            for (width, nearer, dashed, color) in [(1.42, 0.06, 0, isNight ? c(0x0A0D0C) : c(0xFFFFFF)), (1, 0.064, 0, isNight ? c(0xE9EFEC) : c(0x17191A)), (0.09, 0.068, 1, isNight ? c(0x17191A) : c(0xFFFFFF))] as [(Float, Float, Float, SIMD4<Float>)] {
                var r = Ribbon(width: width, nearer: nearer, dashed: dashed, color: color, shift: shift)
                e.setVertexBytes(&r, length: MemoryLayout<Ribbon>.stride, index: 1)
                e.setFragmentBytes(&r, length: MemoryLayout<Ribbon>.stride, index: 1)
                e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: ribbon.count * 2)
            }
        }
        e.endEncoding()
        buffer.present(drawable)
        buffer.commit()
        if time - lastReport > 1.0 / 31 { lastReport = time; tell(land, f, local, here, ground) }
    }

    /// Feet between the lowest and highest ground nearby.
    private func localRelief(_ land: Land, _ p: SIMD2<Double>, _ k: Double) -> Double {
        var lo = Double.infinity, hi = -Double.infinity
        for x in [-9_000.0, -4_500, 0, 4_500, 9_000] { for y in [-9_000.0, -4_500, 0, 4_500, 9_000] { if let h = land.height(p + SIMD2(x, y) * k) { lo = min(lo, h); hi = max(hi, h) } } }
        return hi > lo ? (hi - lo) / k / LandTile.taller * 3.28084 : relief
    }

    private func buildRibbon(_ land: Land, up: Double) {
        let ahead = 34.0 * up, behind = 5.0 * up
        let from = max(0, mile - (isBack ? ahead : behind)), to = min(total, mile + (isBack ? behind : ahead))
        if let r = ribbon, r.version == land.version, r.isBack == isBack, abs(r.from - from) < 1.5, abs(r.to - to) < 1.5 || r.to == total { return }
        guard to - from > 0.05 else { return }
        let step = 0.04 * up, n = max(3, Int((to - from) / step) + 1)
        var at = (0..<n).map { spot(from + (to - from) * Double($0) / Double(n - 1)) }
        // Hairpins are rounded off a little, because the road is drawn much wider than it is.
        for _ in 0..<4 { var q = at; for i in 1..<(n - 1) { q[i] = (at[i - 1] + 2 * at[i] + at[i + 1]) / 4 }; at = q }
        let k = Flat.stretch(at[0].y)
        var high = at.map { land.height($0) ?? .nan }, last = high.first { !$0.isNaN } ?? 0
        for i in high.indices { if high[i].isNaN { high[i] = last } else { last = high[i] } }
        for _ in 0..<6 { var q = high; for i in 1..<(n - 1) { q[i] = (high[i - 1] + 2 * high[i] + high[i + 1]) / 4 }; high = q }
        let origin = at[n / 2]
        var data: [Float] = []
        data.reserveCapacity(n * 6)
        for i in 0..<n {
            var t = at[min(i + 1, n - 1)] - at[max(i - 1, 0)]
            t /= max(simd_length(t), 1e-6)
            let p = at[i] - origin, m = from + (to - from) * Double(i) / Double(n - 1)
            data += [Float(p.x), Float(high[i] + 12 * k), Float(p.y), Float(-t.y), Float(t.x), Float((m * 1609.344 * k).truncatingRemainder(dividingBy: 90_000 * k))]
        }
        guard let b = land.device.makeBuffer(bytes: data, length: data.count * 4) else { return }
        ribbon = (b, n, origin, from, to, land.version, isBack)
    }

    private func tell(_ land: Land, _ f: Frame, _ local: (SIMD3<Double>) -> SIMD3<Float>, _ here: SIMD2<Double>, _ ground: Double) {
        let m = f.projection * f.view
        func screen(_ p: SIMD2<Double>, _ h: Double) -> (CGPoint, Double)? {
            let v = m * SIMD4(local(SIMD3(p.x, h, p.y)), 1)
            guard v.w > 0 else { return nil }
            return (CGPoint(x: Double(v.x / v.w + 1) / 2 * bounds.width, y: Double(1 - v.y / v.w) / 2 * bounds.height), Double(v.w))
        }
        report.here = screen(here, ground)?.0
        if let a = report.here, let b = screen(spot(mile + way * 0.7), land.height(spot(mile + way * 0.7)) ?? ground)?.0 { report.hereTurn = atan2(b.x - a.x, a.y - b.y) * 180 / .pi }
        let k = Flat.stretch(here.y)
        report.labels = towns.filter { ($0.mile - mile) * way > 1.2 && ($0.mile - mile) * way < 30 }.sorted { abs($0.mile - mile) < abs($1.mile - mile) }.prefix(3).compactMap { t in
            let p = spot(t.mile)
            guard let (at, away) = screen(p, (land.height(p) ?? ground) + 150 * k), at.x > 20, at.x < bounds.width - 20, at.y > 40 else { return nil }
            return (t.id, t.name, at, min(1, 9_000 * k / away))
        }
        let ready = land.height(here) != nil && land.tiles.count > 5
        if report.isReady != ready, ready { report.isReady = true }
        let stuck = !ready && land.lastFailed
        if report.isStuck != stuck { report.isStuck = stuck }
    }

    private static func look(from e: SIMD3<Float>, to t: SIMD3<Float>) -> float4x4 {
        let z = simd_normalize(e - t), x = simd_normalize(simd_cross(SIMD3(0, 1, 0), z)), y = simd_cross(z, x)
        return float4x4(SIMD4(x.x, y.x, z.x, 0), SIMD4(x.y, y.y, z.y, 0), SIMD4(x.z, y.z, z.z, 0), SIMD4(-simd_dot(x, e), -simd_dot(y, e), -simd_dot(z, e), 1))
    }
    private static func lens(degrees: Float, aspect: Float, near: Float, far: Float) -> float4x4 {
        let s = 1 / tan(degrees * .pi / 360), z = far / (near - far)
        return float4x4(SIMD4(s / aspect, 0, 0, 0), SIMD4(0, s, 0, 0), SIMD4(0, 0, z, -1), SIMD4(0, 0, z * near, 0))
    }
}
