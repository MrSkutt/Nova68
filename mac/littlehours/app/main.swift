// Little Hours for the Mac: the village of Nova 68's Little Hours, lit by the graphics card, in a window (Window.swift), or on
// the desktop, behind the icons (Desktop.swift). The screen saver (saver/Saver.swift) shows the same.
//
//   F lets time fly, the arrows left and right as long as they are held, up and down let the days go; 1 to 9 are hours of the
//   day, S is the next season, Space is now, C the camera, W the weather, N the northern lights, M the sound, Ctrl-Cmd-F the whole screen. The mouse points at somebody, or at a house; when it has been still for a while the
//   camera goes by itself. Esc leaves. Cmd-D: on the desktop, or not.
//
//   "Little Hours" --shot picture.png [--at "2026-12-24 15.20.00"] [--size 2560x1440] [--who baker] [--snow 0.6] [--alone] …
//   "Little Hours" --sound sounds.wav [--at …] [--seconds 30] [--snow 0.6] [--bangs 1.5]: what is heard, into a file (bangs: a burst so often)
import AppKit
import Metal

let arguments = CommandLine.arguments; if arguments.count == 4 && arguments[1] == "--pack" { try Pack.make(URL(fileURLWithPath: arguments[2]), URL(fileURLWithPath: arguments[3])); exit(0) }
 func option(_ name: String) -> String? { arguments.firstIndex(of: "--" + name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }
let resources = Bundle.main.resourceURL!.appendingPathComponent("village")
func day(_ s: String) -> Date { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); for p in ["yyyy-MM-dd HH.mm.ss", "yyyy-MM-dd HH.mm"] { f.dateFormat = p; if let d = f.date(from: s) { return d } }; return Date() }
var begins = Almanac(); begins.set(option("at").map(day) ?? Date()); let trying = Int(option("try") ?? "0")!                                              // (for a trial: so many seconds, hardly to be seen)
func playing() throws -> Playing { let p = try Playing(begins, resources, scenes: option("scenes").map { URL(fileURLWithPath: $0) }); if let s = option("snow").flatMap(Double.init) { p.renderer.now.wanted = (min(1, s + 0.4) * (s > 0 ? 1 : 0), s) }; if let n = option("north").flatMap(Double.init) { p.renderer.now.wantedNorth = n }; return p }

if let path = option("sound") { if let s = option("snow").flatMap(Double.init) { begins.wanted = (min(1, s + 0.4) * (s > 0 ? 1 : 0), s) }; try Sound.write(path, from: begins, seconds: Double(option("seconds") ?? "30")!, bangsEvery: Double(option("bangs") ?? "0")!); exit(0) }

if let path = option("shot") {
    // a picture, or several (--frames n, --every seconds), without a window
    let v = try playing(), device = v.device, renderer = v.renderer, director = v.director; renderer.patient = true
    let size = (option("size") ?? "2560x1440").split(separator: "x").compactMap { Int($0) }, scale = Float(option("scale") ?? "1")!, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: size[0], height: size[1], mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = device.makeTexture(descriptor: d)!; director.alone = arguments.contains("--alone"); if !director.alone { renderer.camera.unsharp = 0.3 }; var u: Float = Float(option("clock") ?? "20")!; renderer.time = u; let frames = Int(option("frames") ?? "1")!, every = Double(option("every") ?? "0.0167")!, warm = Int(option("warm") ?? "40")!
    func frame(_ dt: Float) { u += dt; renderer.now.add(Double(dt)); renderer.step(dt); director.step(u, dt, pointer: option("point").map { let q = $0.split(separator: ",").compactMap { Float($0) }; return SIMD2(q[0], q[1]) }); let b = renderer.queue.makeCommandBuffer()!; renderer.draw(t, scale: scale, b); b.commit(); b.waitUntilCompleted(); spent = b.gpuEndTime - b.gpuStartTime }; var spent = 0.0
    for _ in 0..<warm { frame(1 / 30) }; if let who = option("who") { director.look(at: who); if let w = option("wide").flatMap(Float.init) { renderer.camera.wide = w }; for _ in 0..<3 { frame(1 / 60) } }
    for k in 0..<frames { frame(Float(every)); var bytes = [UInt8](repeating: 0, count: size[0] * size[1] * 4); t.getBytes(&bytes, bytesPerRow: size[0] * 4, from: MTLRegionMake2D(0, 0, size[0], size[1]), mipmapLevel: 0); let c = CGContext(data: &bytes, width: size[0], height: size[1], bitsPerComponent: 8, bytesPerRow: size[0] * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; let image = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!; try image.write(to: URL(fileURLWithPath: frames == 1 ? path : path.replacingOccurrences(of: ".png", with: String(format: "-%04d.png", k)))) }
    print("\(renderer.now.told), sun \(String(format: "%.1f", renderer.now.sun.up)), cloudy \(String(format: "%.2f", renderer.now.weather.cloudy)), snowing \(String(format: "%.2f", renderer.now.weather.snowing)), \(renderer.bodies.count) outdoors, \(String(format: "%.1f", spent * 1000)) ms on the graphics card"); exit(0)
}

if let path = option("film") {
    // a film: --play "0 home; 6 visit baker 9; 20 fly 21.30; 30 clock 2026-12-24 23.10.00; 40 end"
    let v = try playing(); v.renderer.patient = true; try film(v, path, size: (option("size") ?? "1920x1080").split(separator: "x").compactMap { Int($0) }, play: option("play")!); exit(0)
}

let app = NSApplication.shared, delegate = App(); app.delegate = delegate; app.run()
