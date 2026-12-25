// What is drawn, in which order: see shaders.metal
import AppKit
import Metal
import MetalFX
import simd

struct Uniforms { var view = F4(), size = F4(), sun = F4(), sunlight = F4(), air = F4(), top = F4(), foot = F4(), moon = F4(), bake = F4(), focus = F4(); var lit = (F4(), F4(), F4(), F4(), F4(), F4(), F4(), F4()); var north = F4() }
struct ShineOut { var at: F4; var way: F4 }
struct BodyOut { var at: F4; var turn: F4; var from: SIMD4<UInt32>; var light: F4 }
struct PuffOut { var at: F4; var look: F4 }
struct Camera { var x: Float = 320, y: Float = 180, wide: Float = 640; var focus: Float = 890, unsharp: Float = 0.55 }
struct Steam { var at: F3; var born: Float; var drift: Float }

final class Renderer {
    let device: MTLDevice, queue: MTLCommandQueue, scene: Scene, life: Life; var now = Almanac(); var time: Float = 0; var camera = Camera(); var jumped = true; var words: [Words] = []; var snowSize: Float = 1
    private var pipes: [String: MTLRenderPipelineState] = [:], lit: MTLTexture?, litAt: Float = -1, hdr: MTLTexture?, far: MTLTexture?, plain: MTLTexture?, large: MTLTexture?, scaler: MTLFXSpatialScaler?, shines: MTLBuffer, posts: MTLBuffer, manyShines = 0, steam: [Steam] = []
    private(set) var bodies: [(person: Person, screen: (x: Float, y: Float, far: Float), high: Float)] = []; private(set) var spent = 0.0

    init(_ device: MTLDevice, _ scene: Scene, _ life: Life, shaders: String) throws {
        self.device = device; self.scene = scene; self.life = life; queue = device.makeCommandQueue()!; let all = scene.told.shines.map { ShineOut(at: F4($0.at[0], $0.at[1], $0.at[2], Float($0.light)), way: F4($0.way?[0] ?? 0, $0.way?[1] ?? 0, $0.way?[2] ?? 0, $0.much)) }; manyShines = all.count; shines = device.makeBuffer(bytes: all, length: all.count * MemoryLayout<ShineOut>.stride)!; let p = scene.told.posts.map { ShineOut(at: F4($0.at[0], $0.at[1], $0.at[2], Float($0.light)), way: F4(0, 0, 0, 1)) }; posts = device.makeBuffer(bytes: p, length: p.count * MemoryLayout<ShineOut>.stride)!
        let library = try device.makeLibrary(source: shaders, options: nil); enum Mix { case none, over, darker }
        func pipe(_ v: String, _ f: String, _ format: MTLPixelFormat, far: Bool? = nil, _ mix: Mix = .none) throws { let d = MTLRenderPipelineDescriptor(); d.vertexFunction = library.makeFunction(name: v); d.fragmentFunction = library.makeFunction(name: f); let c = d.colorAttachments[0]!; c.pixelFormat = format; if mix != .none { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = mix == .over ? .one : .zero; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .zero; c.destinationAlphaBlendFactor = .one }; if let far { d.colorAttachments[1].pixelFormat = .r32Float; if !far { d.colorAttachments[1].writeMask = [] } }; pipes[f] = try device.makeRenderPipelineState(descriptor: d) }
        try pipe("full", "light", .rgba16Float); try pipe("full", "village", .rgba16Float, far: true); try pipe("person", "shadow", .rgba16Float, far: false, .darker); try pipe("person", "people", .rgba16Float, far: true, .over); try pipe("puff", "puffs", .rgba16Float, far: false, .over); try pipe("flake", "flakes", .rgba16Float, far: false, .over); try pipe("full", "finish", .bgra8Unorm); try pipe("full", "copy", .bgra8Unorm); try pipe("card", "cards", .bgra8Unorm, .over)
    }
    private func texture(_ f: MTLPixelFormat, _ w: Int, _ h: Int, mips: Bool = false, storage: MTLStorageMode = .private) -> MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: mips); d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = storage; return device.makeTexture(descriptor: d)! }

    // The part of the village that is seen, in the shape of the window; never past what has been worked out
    func view(_ aspect: Float) -> F4 {
        let t = scene.told, across = Float(t.width) / t.scale, down = Float(t.height) / t.scale, whole = aspect >= 16 / 9 ? min(across, 360 * aspect) : min(across, down * aspect, 640); let w = min(whole, camera.wide * (aspect >= 16 / 9 ? aspect * 9 / 16 : 1)), h = w / aspect
        return F4(min(t.left + across - w, max(t.left, camera.x - w / 2)), min(t.top + down - h, max(t.top, camera.y - h / 2)), w, h)
    }
    private func uniforms(_ w: Int, _ h: Int) -> Uniforms {
        var u = Uniforms(); let sky = now.sky, weather = now.weather, up = now.sun.up, moon = now.moon, c = Float(weather.cloudy), dark = Float(min(1, max(0, (up + 4) * -0.12))); u.view = view(Float(w) / Float(h)); u.size = F4(Float(w), Float(h), time, day())
        u.sun = F4(Almanac.way(min(1, max(0, sky.part)), declination: scene.told.declination), c); u.sunlight = F4(sky.light, Float(sky.part) * Float(scene.told.suns) - 0.5); u.air = F4(sky.air, dark); u.top = F4(sky.top, Float(weather.snowing)); u.foot = F4(sky.foot, 0.42 * (0.45 + 0.8 * c + 1.1 * Float(weather.snowing))); let part = Float(moon.part); u.moon = F4(594 - 560 * part, 46 - 40 * sin(part * .pi), Float(now.moonAge), moon.up > 0 ? (1 - c * 0.88) * (up > -4 ? 0.45 : 1) : 0); u.bake = F4(scene.told.left, scene.told.top, scene.told.scale, Float(scene.told.posts.count)); u.focus = F4(camera.focus, camera.unsharp, 1, snowSize)
        withUnsafeMutableBytes(of: &u.lit) { let f = $0.bindMemory(to: Float.self); for (k, v) in life.lit.enumerated() where k < 32 { f[k] = v } }; u.north.x = Float(now.north); u.north.y = Float(scene.told.lights.firstIndex(of: "tree") ?? 99); u.air += F4(0.012, 0.06, 0.035, 0) * u.north.x * (0.8 + 0.2 * sin(time * 0.21)); return u
    }
    // How far the season has gone: 0 its beginning, 1 its middle, 2 its end (winter's are 1 December, 25 January and 20 March)
    private func day() -> Float { let d = now.date, begins = d.month == 12 ? d.day! - 1 : 30 + d.day! + (d.month == 2 ? 31 : d.month == 3 ? 59 : 0); let t = Float(max(0, begins)); return t < 55 ? t / 55 : min(2, 1 + (t - 55) / 54) }

    func step(_ dt: Float) { time += dt; life.live(now, dt: dt, jumped: jumped); life.lights(now, dt: dt, jumped: jumped); if jumped { litAt = -1; steam = [] }; jumped = false }

    // scale: how large it is worked out before it is made as large as the target
    func draw(_ target: MTLTexture, scale: Float, _ buffer: MTLCommandBuffer) {
        let w = max(64, Int(Float(target.width) * scale)), h = max(36, Int(Float(target.height) * scale)); if hdr?.width != w || hdr?.height != h { hdr = texture(.rgba16Float, w, h, mips: true); far = texture(.r32Float, w, h); plain = texture(.bgra8Unorm, w, h); scaler = nil }; var u = uniforms(w, h); if lit == nil { lit = texture(.rgba16Float, scene.told.width, scene.told.height) }
        func pass(_ to: [MTLTexture], clear: Bool = false) -> MTLRenderCommandEncoder { let d = MTLRenderPassDescriptor(); for (k, t) in to.enumerated() { d.colorAttachments[k].texture = t; d.colorAttachments[k].loadAction = .dontCare; d.colorAttachments[k].storeAction = .store }; let e = buffer.makeRenderCommandEncoder(descriptor: d)!; e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); return e }
        let t = scene.textures
        if litAt < 0 || abs(time - litAt) > 1.0 / 14 { let e = pass([lit!]); e.setRenderPipelineState(pipes["light"]!); for (k, n) in ["colour0", "colour1", "colour2", "facing", "lamps", "sky"].enumerated() { e.setFragmentTexture(t[n], index: k) }; for k in 0..<8 { e.setFragmentTexture(t["sun\(k)"], index: 6 + k) }; e.setFragmentTexture(t["lampsmore"], index: 14); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding(); litAt = time }
        let e = pass([hdr!, far!]); e.setRenderPipelineState(pipes["village"]!); e.setFragmentBuffer(posts, offset: 0, index: 1); e.setFragmentTexture(lit, index: 0); e.setFragmentTexture(t["facing"], index: 1); e.setFragmentTexture(t["colour1"], index: 2); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        e.setFragmentTexture(t["facing"], index: 0); e.setVertexTexture(t["facing"], index: 0); for k in 0..<8 { e.setVertexTexture(t["sun\(k)"], index: 1 + k) }; var many = UInt32(manyShines); e.setFragmentBuffer(shines, offset: 0, index: 3); e.setFragmentBytes(&many, length: 4, index: 4); e.setVertexBuffer(shines, offset: 0, index: 3); e.setVertexBytes(&many, length: 4, index: 4)
        let (all, shadows, shapes) = everybody(); if !all.isEmpty { let b = device.makeBuffer(bytes: all, length: all.count * MemoryLayout<BodyOut>.stride)!, d = device.makeBuffer(bytes: shadows, length: shadows.count * MemoryLayout<BodyOut>.stride)!, s = device.makeBuffer(bytes: shapes, length: shapes.count * MemoryLayout<Shape>.stride)!; e.setRenderPipelineState(pipes["shadow"]!); e.setVertexBuffer(d, offset: 0, index: 1); e.setFragmentBuffer(d, offset: 0, index: 1); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: shadows.count); e.setRenderPipelineState(pipes["people"]!); e.setVertexBuffer(b, offset: 0, index: 1); e.setFragmentBuffer(b, offset: 0, index: 1); e.setFragmentBuffer(s, offset: 0, index: 2); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: all.count) }
        let puffs = smoke(); if !puffs.isEmpty { let b = device.makeBuffer(bytes: puffs, length: puffs.count * MemoryLayout<PuffOut>.stride)!; e.setRenderPipelineState(pipes["puffs"]!); e.setVertexBuffer(b, offset: 0, index: 1); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: puffs.count) }
        let flakes = Int(now.weather.snowing * 11000); if flakes > 0 { e.setRenderPipelineState(pipes["flakes"]!); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: flakes) }; e.endEncoding()
        let m = buffer.makeBlitCommandEncoder()!; m.generateMipmaps(for: hdr!); m.endEncoding(); let same = w == target.width && h == target.height
        if !same && scaler == nil { let d = MTLFXSpatialScalerDescriptor(); d.inputWidth = w; d.inputHeight = h; d.outputWidth = target.width; d.outputHeight = target.height; d.colorTextureFormat = .bgra8Unorm; d.outputTextureFormat = .bgra8Unorm; d.colorProcessingMode = .perceptual; scaler = d.makeSpatialScaler(device: device); large = texture(.bgra8Unorm, target.width, target.height) }
        let f = pass([same ? target : plain!]); f.setRenderPipelineState(pipes["finish"]!); f.setFragmentTexture(hdr, index: 0); f.setFragmentTexture(far, index: 1); f.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); if same { cards(f, target); f.endEncoding(); return }; f.endEncoding()
        if let scaler { scaler.colorTexture = plain; scaler.outputTexture = large; scaler.encode(commandBuffer: buffer) }; let g = pass([target]); g.setRenderPipelineState(pipes["copy"]!); g.setFragmentTexture(scaler == nil ? plain : large, index: 0); g.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); cards(g, target); g.endEncoding()
    }
    private func cards(_ e: MTLRenderCommandEncoder, _ target: MTLTexture) {
        for word in words where word.much > 0.004 { guard let t = word.picture(device, CGFloat(target.width), CGFloat(target.height)) else { continue }; e.setRenderPipelineState(pipes["cards"]!); let w = Float(t.width) / Float(target.width), h = Float(t.height) / Float(target.height); var c = (F4(word.at.x - w * word.anchor.x, word.at.y - h * word.anchor.y, w, h), F4(word.much, 0, 0, 0)); e.setVertexBytes(&c, length: 32, index: 0); e.setFragmentBytes(&c, length: 32, index: 0); e.setFragmentTexture(t, index: 0); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4) }
    }

    private func everybody() -> ([BodyOut], [BodyOut], [Shape]) {
        var out: [(Float, BodyOut, BodyOut)] = [], shapes: [Shape] = []; bodies = []; let dark = Float(min(1, max(0, (now.sun.up - 2) * -0.25)))
        for p in life.people where p.here { guard let look = Look.winter[p.key] else { continue }; let s = look.shapes(stride: p.stride, walks: p.walks, works: p.works, time: time + Float(p.who) * 3.1), beast = look.kind != "", high: Float = beast ? 6 * look.tall : 10.8 * look.tall, round: Float = beast ? 12 * look.tall : 12.6 * look.tall, eye = Eye.see(p.at); bodies.append((p, eye, high * 2)); let f = SIMD2(cos(p.turned), sin(p.turned)); var light = F4(); if look.has == "lantern" { let h = F3(p.at.x + (f.x * 2.4 + f.y * 3.5) * look.tall, p.at.y + (f.y * 2.4 - f.x * 3.5) * look.tall, p.at.z + 6 * look.tall); light = F4(h, 55 * dark) }
            let b = BodyOut(at: F4(p.at, look.tall), turn: F4(p.turned, round, high, 0), from: [UInt32(shapes.count), UInt32(s.count), 0, 0], light: light); var d = b; d.turn = F4(p.turned, 46, 6, 0); shapes += s; d.turn.z = beast ? 6 * look.tall : 10.8 * look.tall; d.turn.y = 46; out.append((eye.far, b, d)) }
        for c in life.cars where abs(c.at.x) < 760 { let s = Look.car(engine: c.engine, time: time, turn: 0), eye = Eye.see(c.at), b = BodyOut(at: F4(c.at, 1), turn: F4(c.east ? 0 : .pi, 33, 13, 0), from: [UInt32(shapes.count), UInt32(s.count), 1, 0], light: F4()); shapes += s; var d = b; d.turn.y = 46; out.append((eye.far, b, d)) }
        out.sort { $0.0 > $1.0 }; return (out.map { $0.1 }, out.map { $0.2 }, shapes)
    }
    private func smoke() -> [PuffOut] {
        var out: [PuffOut] = []; for (k, c) in scene.told.chimneys.enumerated() where life.fire[c.light] { for j in 0..<16 { let age = fract(time / 11 + Float(j) / 16 + Float(k) * 0.37), sway = sin(time * 0.21 + Float(k)) * 5; out.append(PuffOut(at: F4(c.at[0] + age * age * 34 + sway * age, c.at[1], c.at[2] - 5 + age * 46 * (1 - age * 0.25), 2.0 + age * 10), look: F4(min(1, age * 8) * (1 - age) * (1 - age) * 0.62, age, Float(k * 16 + j), 0))) } }
        if let car = life.cars.first(where: { $0.engine }), abs(car.at.x) < 760 { let at = car.at + F3(car.east ? 20 : -20, 0, 27), last = steam.last; if last == nil || time - last!.born > 0.13 { steam.append(Steam(at: at, born: time, drift: Float.random(in: -1...1))) } }; steam.removeAll { time - $0.born > 7 }; for s in steam { let age = (time - s.born) / 7; out.append(PuffOut(at: F4(s.at.x + age * 14 + s.drift * age * 8, s.at.y, s.at.z + sqrt(age) * 30, 2.6 + sqrt(age) * 13), look: F4((1 - age) * (1 - age) * 0.75, age, s.drift * 40, 0))) }
        out.sort { $0.at.y > $1.at.y }; if let tree = scene.told.lights.firstIndex(of: "tree"), life.lit[tree] > 0.01 { for (k, b) in scene.told.bulbs.enumerated() { out.append(PuffOut(at: F4(b.at[0], b.at[1], b.at[2], 4.6), look: F4(life.lit[tree] * (0.72 + 0.28 * sin(time * 1.3 + Float(k) * 2.9)), 0, Float(b.colour), 1))) } }; return out
    }
}

// Some words, drawn once and shown more or less
final class Words {
    var text: NSAttributedString? { didSet { if text != oldValue { made = nil } } }; var at = SIMD2<Float>(0.5, 0.9), anchor = SIMD2<Float>(0.5, 1), much: Float = 0; private var made: MTLTexture?, size = CGSize.zero; let make: (CGFloat) -> NSAttributedString?
    init(at: SIMD2<Float>, anchor: SIMD2<Float>, _ make: @escaping (CGFloat) -> NSAttributedString?) { self.at = at; self.anchor = anchor; self.make = make }
    func again() { made = nil }
    func picture(_ device: MTLDevice, _ w: CGFloat, _ h: CGFloat) -> MTLTexture? {
        if let made, size == CGSize(width: w, height: h) { return made }; size = CGSize(width: w, height: h); guard let t = make(h) else { return nil }; let edge = h * 0.03, box = t.boundingRect(with: CGSize(width: w * 0.62, height: h), options: [.usesLineFragmentOrigin, .usesFontLeading]), pw = Int(box.width + edge * 2) + 1, ph = Int(box.height + edge * 2) + 1
        guard let c = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }; NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false); c.setShadow(offset: .zero, blur: h * 0.014, color: CGColor(gray: 0, alpha: 0.95)); for _ in 0..<2 { t.draw(with: CGRect(x: edge, y: edge, width: box.width + 2, height: box.height), options: [.usesLineFragmentOrigin, .usesFontLeading]) }; NSGraphicsContext.restoreGraphicsState()
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: pw, height: ph, mipmapped: false), m = device.makeTexture(descriptor: d)!; m.replace(region: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0, withBytes: c.data!, bytesPerRow: pw * 4); made = m; return m
    }
}
