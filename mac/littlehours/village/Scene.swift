// The village as make_village.cs has seen it (fine.cs), packed (Pack.swift): what the file tells, and its planes as textures.
// The colours of the day are mixed when it is another day, and of the sun's times the two that are needed are here
import Foundation
import Metal
import simd

final class Scene {
    struct Place: Decodable { let name: String; let at: [Float] }
    struct Shine: Decodable { let light: Int; let at: [Float]; let much: Float; let way: [Float]?; let reach: Float }
    struct Spot: Decodable { let light: Int; let at: [Float] }
    struct Bulb: Decodable { let at: [Float]; let colour: Int }
    struct Grid: Decodable { let left: Float; let near: Float; let step: Float; let across: Int; let deep: Int }
    struct Told: Decodable { let season: String; let scene: String; let width: Int; let height: Int; let scale: Float; let left: Float; let top: Float; let suns: Int; let declination: Double; let places: [Place]; let ways: [[String]]; let lights: [String]; let names: [String]; let shines: [Shine]; let posts: [Spot]; let chimneys: [Spot]; let bulbs: [Bulb]; let clock: [Float]; let grid: Grid; let streams: [Stream] }
    let told: Told, facing: MTLTexture, lamps: MTLTexture, lampsMore: MTLTexture, sky: MTLTexture, sways: MTLTexture, ids: MTLTexture; private(set) var colour: MTLTexture                  // (ids: what shines by itself or is water, and what it is called)
    private let device: MTLDevice, data: Data, at: [String: (Int, Stream)], cover: [UInt8]; private var heights: [Float] = [], names: [UInt8] = [], far: [UInt16] = []; private var count: Int { told.width * told.height }
    private var suns: [Int: MTLTexture] = [:], day: Float = -9, busy = false; private let lock = NSLock(), queue = DispatchQueue(label: "scene", qos: .userInitiated)
    var season: Season { ["winter": .winter, "spring": .spring, "summer": .summer][told.season] ?? .autumn }

    init(_ file: URL, _ device: MTLDevice, day: Float, sun: Float) throws {
        data = try Data(contentsOf: file, options: .mappedIfSafe); self.device = device; let n = Int(data.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }); told = try JSONDecoder().decode(Told.self, from: data.subdata(in: 4..<4 + n)); var where_: [String: (Int, Stream)] = [:], o = 4 + n; for s in told.streams { where_[s.name] = (o, s); o += s.packed }; at = where_; let d = data, a = at, t = told, count = t.width * t.height
        func read(_ name: String) -> [UInt8]? { guard let (o, s) = a[name] else { return nil }; return Pack.open(d, o, s.packed, s.wide == 4 ? t.grid.across * t.grid.deep * 4 : count * s.wide) }
        let wanted = ["facing.0", "facing.1", "facing.2", "facing.3", "lamps.0", "lamps.1", "lamps.2", "lamps.3", "lampsmore.0", "lampsmore.1", "lampsmore.2", "lampsmore.3", "sky.0", "sways.0", "colour0.3", "colour1.3", "colour2.3", "ground"]; var got = [[UInt8]?](repeating: nil, count: wanted.count); let guard_ = NSLock(); DispatchQueue.concurrentPerform(iterations: wanted.count) { k in let b = read(wanted[k]); guard_.lock(); got[k] = b; guard_.unlock() }; guard got.allSatisfy({ $0 != nil && !$0!.isEmpty }) else { throw CocoaError(.fileReadCorruptFile) }; let p = got.map { $0! }
        facing = Scene.texture(device, .rgba16Unorm, t) { (o: UnsafeMutablePointer<UInt16>, k: Int) in for c in 0..<3 { o[c] = UInt16((UInt32(p[c][k]) << 8 | UInt32(p[c][count + k])) * 65535 / 1023) }; o[3] = UInt16(p[3][k]) << 8 | UInt16(p[3][count + k]) }
        lamps = Scene.texture(device, .rgba8Uint, t) { (o: UnsafeMutablePointer<UInt8>, k: Int) in for c in 0..<4 { o[c] = p[4 + c][k] } }; lampsMore = Scene.texture(device, .rgba8Uint, t) { (o: UnsafeMutablePointer<UInt8>, k: Int) in for c in 0..<4 { o[c] = p[8 + c][k] } }; ids = Scene.texture(device, .rg8Unorm, t) { (o: UnsafeMutablePointer<UInt8>, k: Int) in o[0] = p[15][k]; o[1] = p[16][k] }; sky = Scene.plain(device, t, p[12]); sways = Scene.plain(device, t, p[13]); cover = p[14]; names = p[16]; far = (0..<count).map { UInt16(p[3][$0]) << 8 | UInt16(p[3][count + $0]) }; heights = p[17].withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        colour = ids; colour = mixed(day); self.day = day; let k = Int(sun); for i in [k, k + 1] { suns[i] = seen(i) }
    }
    // (a texture whose pixels are made on all the cores)
    private static func texture<T>(_ device: MTLDevice, _ f: MTLPixelFormat, _ t: Told, _ make: @escaping (UnsafeMutablePointer<T>, Int) -> Void) -> MTLTexture {
        let each = f == .rgba16Unorm ? 8 : f == .rg8Unorm ? 2 : 4, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: t.width, height: t.height, mipmapped: false); d.usage = .shaderRead; d.storageMode = .shared; let x = device.makeTexture(descriptor: d)!, many = 16, rows = (t.height + many - 1) / many
        DispatchQueue.concurrentPerform(iterations: many) { part in let y0 = part * rows, y1 = min(t.height, y0 + rows); if y1 <= y0 { return }; let room = UnsafeMutableRawPointer.allocate(byteCount: (y1 - y0) * t.width * each, alignment: 16), o = room.bindMemory(to: T.self, capacity: (y1 - y0) * t.width * each / MemoryLayout<T>.stride), step = each / MemoryLayout<T>.stride; for k in 0..<(y1 - y0) * t.width { make(o + k * step, y0 * t.width + k) }; x.replace(region: MTLRegionMake2D(0, y0, t.width, y1 - y0), mipmapLevel: 0, withBytes: room, bytesPerRow: t.width * each); room.deallocate() }; return x
    }
    private static func plain(_ device: MTLDevice, _ t: Told, _ b: [UInt8]) -> MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: t.width, height: t.height, mipmapped: false); d.usage = .shaderRead; d.storageMode = .shared; let x = device.makeTexture(descriptor: d)!; x.replace(region: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0, withBytes: b, bytesPerRow: t.width); return x }
    private func stream(_ name: String) -> [UInt8] { guard let (o, s) = at[name] else { return [UInt8](repeating: 0, count: count) }; return Pack.open(data, o, s.packed, count * s.wide) ?? [UInt8](repeating: 0, count: count) }
    private func seen(_ sun: Int) -> MTLTexture { Scene.plain(device, told, stream("sun\(min(told.suns - 1, max(0, sun)))")) }
    // The colours when so much of the season has gone (0 – 2)
    private func mixed(_ day: Float) -> MTLTexture {
        let first = day < 1 ? 0 : 1, much = Int32(min(1, max(0, day - Float(first))) * 256), names = (0..<3).map { "colour\(first).\($0)" } + (0..<3).map { "colour\(first + 1).\($0)" }; var got = [[UInt8]](repeating: [], count: 6); let guard_ = NSLock(); DispatchQueue.concurrentPerform(iterations: 6) { k in var b = self.stream(names[k]); b.withUnsafeMutableBufferPointer { p in var last: UInt8 = 0; for i in 0..<p.count { last = last &+ p[i]; p[i] = last } }; guard_.lock(); got[k] = b; guard_.unlock() }; let p = got, cover = self.cover
        return Scene.texture(device, .rgba8Unorm, told) { (o: UnsafeMutablePointer<UInt8>, k: Int) in for c in 0..<3 { let a = Int32(p[c][k]), b = Int32(p[c + 3][k]); o[c] = UInt8(clamping: a + (((b - a) * much + 128) >> 8)) }; o[3] = cover[k] }
    }
    // The sun's two times nearest to `sun`, and how far it is from the one to the other. They are fetched when they are not here: until then the ones that are
    func suns(_ sun: Float, wait: Bool) -> (MTLTexture, MTLTexture, Float) {
        let s = min(Float(told.suns) - 1.02, max(0, sun)), k = Int(s); lock.lock(); let a = suns[k], b = suns[k + 1], near = suns.min { abs($0.key - k) < abs($1.key - k) }!; lock.unlock(); if let a, let b { return (a, b, s - Float(k)) }
        let fetch = { [self] in for i in [k, k + 1] { lock.lock(); let has = suns[i] != nil; lock.unlock(); if !has { let t = seen(i); lock.lock(); suns[i] = t; for old in suns.keys where abs(old - k) > 2 { suns[old] = nil }; lock.unlock() } } }
        if wait { fetch(); return suns(sun, wait: false) }; if !busy { busy = true; queue.async { fetch(); DispatchQueue.main.async { self.busy = false } } }; return (near.value, near.value, 0)
    }
    func today(_ day: Float, wait: Bool) { if abs(day - self.day) < 0.006 { return }; if wait { colour = mixed(day); self.day = day; return }; if busy { return }; busy = true; queue.async { [self] in let t = mixed(day); DispatchQueue.main.async { self.colour = t; self.day = day; self.busy = false } } }

    // How high the ground is
    func ground(_ x: Float, _ y: Float) -> Float { let g = told.grid, u = min(Float(g.across) - 1.001, max(0, (x - g.left) / g.step)), v = min(Float(g.deep) - 1.001, max(0, (y - g.near) / g.step)), i = Int(u), j = Int(v), a = u - Float(i), b = v - Float(j), o = j * g.across + i; return (heights[o] * (1 - a) + heights[o + 1] * a) * (1 - b) + (heights[o + g.across] * (1 - a) + heights[o + g.across + 1] * a) * b }
    private func pixel(_ x: Float, _ y: Float) -> Int? { let i = Int((x - told.left) * told.scale), j = Int((y - told.top) * told.scale); return i >= 0 && j >= 0 && i < told.width && j < told.height ? j * told.width + i : nil }
    func name(_ x: Float, _ y: Float) -> String { pixel(x, y).map { told.names[Int(names[$0])] } ?? "" }
    func far(_ x: Float, _ y: Float) -> Float { pixel(x, y).map { Float(far[$0]) / 20 } ?? 0 }
}

// The one place the village is seen from, in the pixels of the 640 × 360 it was made for
enum Eye {
    static let at = F3(0, -700, 232), pitch: Float = 0.136, ahead = F3(0, cos(pitch), -sin(pitch)), up = F3(0, sin(pitch), cos(pitch))
    static func see(_ p: F3) -> (x: Float, y: Float, far: Float) { let q = p - at, d = simd_dot(q, ahead); return (320 + q.x * 640 / d, 180 - simd_dot(q, up) * 640 / d, d) }
}
