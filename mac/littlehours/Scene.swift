// The village as make_village.cs has seen it (fine.cs): what the file tells, and its planes as textures
import Compression
import Foundation
import Metal
import simd

final class Scene {
    struct Place: Decodable { let name: String; let at: [Float] }
    struct Shine: Decodable { let light: Int; let at: [Float]; let much: Float; let way: [Float]?; let reach: Float }
    struct Spot: Decodable { let light: Int; let at: [Float] }
    struct Bulb: Decodable { let at: [Float]; let colour: Int }
    struct Plane: Decodable { let name: String; let bytes: Int; let packed: Int }
    struct Grid: Decodable { let left: Float; let near: Float; let step: Float; let across: Int; let deep: Int }
    struct Told: Decodable { let season: String; let scene: String; let width: Int; let height: Int; let scale: Float; let left: Float; let top: Float; let suns: Int; let declination: Double; let places: [Place]; let ways: [[String]]; let lights: [String]; let names: [String]; let shines: [Shine]; let posts: [Spot]; let chimneys: [Spot]; let bulbs: [Bulb]; let clock: [Float]; let grid: Grid; let planes: [Plane] }
    let told: Told; private(set) var textures: [String: MTLTexture] = [:]; private var heights: [Float] = []; private(set) var names: [UInt8] = []; private(set) var far: [UInt16] = []

    init(_ file: URL, _ device: MTLDevice) throws {
        let data = try Data(contentsOf: file, options: .mappedIfSafe), n = Int(data.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }); told = try JSONDecoder().decode(Told.self, from: data.subdata(in: 4..<4 + n)); var at = 4 + n; let count = told.width * told.height
        for p in told.planes {
            let whole = p.name == "ground" ? told.grid.across * told.grid.deep * 4 : count * p.bytes; var bytes = [UInt8](repeating: 0, count: whole); let got = data.withUnsafeBytes { compression_decode_buffer(&bytes, whole, $0.baseAddress!.advanced(by: at).assumingMemoryBound(to: UInt8.self), p.packed, nil, COMPRESSION_ZLIB) }; guard got == whole else { throw CocoaError(.fileReadCorruptFile) }; at += p.packed
            if p.name == "ground" { heights = bytes.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }; continue }
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: p.bytes == 1 ? .r8Unorm : p.bytes == 8 ? .rgba16Unorm : p.name.hasPrefix("lamps") ? .rgba8Uint : .rgba8Unorm, width: told.width, height: told.height, mipmapped: false); d.usage = .shaderRead; d.storageMode = .shared; let t = device.makeTexture(descriptor: d)!; t.replace(region: MTLRegionMake2D(0, 0, told.width, told.height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: told.width * p.bytes); t.label = p.name; textures[p.name] = t
            if p.name == "colour2" { names = (0..<count).map { bytes[$0 * 4 + 3] } }; if p.name == "facing" { far = bytes.withUnsafeBytes { let q = $0.bindMemory(to: UInt16.self); return (0..<count).map { q[$0 * 4 + 3] } } }
        }
    }
    var season: Season { ["winter": .winter, "spring": .spring, "summer": .summer][told.season] ?? .autumn }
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
