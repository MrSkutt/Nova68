// Little Hours for the Mac: the village of Nova 68's Little Hours, lit by the graphics card, in a window. The screen saver
// (saver/Saver.swift) shows the same.
//
//   F lets time fly, the arrows left and right as long as they are held, up and down let the days go; 1 to 9 are hours of the
//   day, S is the next season, Space is now, C the camera, W the weather, N the northern lights, Ctrl-Cmd-F the whole screen. The mouse points at somebody, or at a house; when it has been still for a while the
//   camera goes by itself. Esc leaves.
//
//   "Little Hours" --shot picture.png [--at "2026-12-24 15.20.00"] [--size 2560x1440] [--who baker] [--snow 0.6] [--alone] …
import AppKit
import MetalKit

let arguments = CommandLine.arguments; if arguments.count == 4 && arguments[1] == "--pack" { try Pack.make(URL(fileURLWithPath: arguments[2]), URL(fileURLWithPath: arguments[3])); exit(0) }
 func option(_ name: String) -> String? { arguments.firstIndex(of: "--" + name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }
let resources = Bundle.main.resourceURL!.appendingPathComponent("village"), device = MTLCreateSystemDefaultDevice()!
func day(_ s: String) -> Date { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); for p in ["yyyy-MM-dd HH.mm.ss", "yyyy-MM-dd HH.mm"] { f.dateFormat = p; if let d = f.date(from: s) { return d } }; return Date() }
var begins = Almanac(); begins.set(option("at").map(day) ?? Date()); let scenes = try Scenes(device, option("scenes").map { URL(fileURLWithPath: $0) } ?? resources, begins), life = Life(scenes, texts: resources), renderer = try Renderer(device, scenes, life, shaders: try String(contentsOf: resources.appendingPathComponent("shaders.metal"), encoding: .utf8)), director = Director(life, renderer); life.turn(begins.season); renderer.now.latitude = life.latitude

renderer.now = { var n = begins; n.latitude = life.latitude; return n }(); renderer.patient = option("shot") != nil || option("film") != nil; if let s = option("snow").flatMap(Double.init) { renderer.now.wanted = (min(1, s + 0.4) * (s > 0 ? 1 : 0), s) }

if let n = option("north").flatMap(Double.init) { renderer.now.wantedNorth = n }

if let path = option("shot") {
    // a picture, or several (--frames n, --every seconds), without a window
    let size = (option("size") ?? "2560x1440").split(separator: "x").compactMap { Int($0) }, scale = Float(option("scale") ?? "1")!, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: size[0], height: size[1], mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = device.makeTexture(descriptor: d)!; director.alone = arguments.contains("--alone"); if !director.alone { renderer.camera.unsharp = 0.3 }; var u: Float = Float(option("clock") ?? "20")!; renderer.time = u; let frames = Int(option("frames") ?? "1")!, every = Double(option("every") ?? "0.0167")!, warm = Int(option("warm") ?? "40")!
    func frame(_ dt: Float) { u += dt; renderer.now.add(Double(dt)); renderer.step(dt); director.step(u, dt, pointer: option("point").map { let q = $0.split(separator: ",").compactMap { Float($0) }; return SIMD2(q[0], q[1]) }); let b = renderer.queue.makeCommandBuffer()!; renderer.draw(t, scale: scale, b); b.commit(); b.waitUntilCompleted(); spent = b.gpuEndTime - b.gpuStartTime }; var spent = 0.0
    for _ in 0..<warm { frame(1 / 30) }; if let who = option("who") { director.look(at: who); if let w = option("wide").flatMap(Float.init) { renderer.camera.wide = w }; for _ in 0..<3 { frame(1 / 60) } }
    for k in 0..<frames { frame(Float(every)); var bytes = [UInt8](repeating: 0, count: size[0] * size[1] * 4); t.getBytes(&bytes, bytesPerRow: size[0] * 4, from: MTLRegionMake2D(0, 0, size[0], size[1]), mipmapLevel: 0); let c = CGContext(data: &bytes, width: size[0], height: size[1], bitsPerComponent: 8, bytesPerRow: size[0] * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; let image = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!; try image.write(to: URL(fileURLWithPath: frames == 1 ? path : path.replacingOccurrences(of: ".png", with: String(format: "-%04d.png", k)))) }
    print("\(renderer.now.told), sun \(String(format: "%.1f", renderer.now.sun.up)), cloudy \(String(format: "%.2f", renderer.now.weather.cloudy)), snowing \(String(format: "%.2f", renderer.now.weather.snowing)), \(renderer.bodies.count) outdoors, \(String(format: "%.1f", spent * 1000)) ms on the graphics card"); exit(0)
}

if let path = option("film") {
    // a film: --play "0 home; 6 visit baker 9; 20 fly 21.30; 30 clock 2026-12-24 23.10.00; 40 end"
    try film(path, size: (option("size") ?? "1920x1080").split(separator: "x").compactMap { Int($0) }, play: option("play")!); exit(0)
}

// ── The window ──
let trying = Int(option("try") ?? "0")!                                              // (for a trial: so many seconds, hardly to be seen)
final class View: MTKView, MTKViewDelegate {
    var held: Set<UInt16> = [], flying = false, speed = 0.0, isNow = true, wasAt = CACurrentMediaTime(), moved = CACurrentMediaTime() - 100, pointer: SIMD2<Float>?, clock: Float = 0, camera = true, noPointer = false, drawn = 0, ran = 1.0
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with e: NSEvent) {
        guard !e.modifierFlags.contains(.command) else { return super.keyDown(with: e) }; held.insert(e.keyCode); if e.isARepeat { return }
        switch e.charactersIgnoringModifiers?.lowercased() ?? "" { case "f": flying.toggle(); case " ", "\r": flying = false; isNow = true; renderer.now.set(Date()); renderer.jumped = true; director.tellTime(4)
        case "s": var n = renderer.now; n.visit(Season(rawValue: (n.season.rawValue + 1) % 4)!, forward: true); renderer.now = n; isNow = false; flying = false; director.tellTime(6)
        case "c": camera.toggle(); if camera { moved = 0 } else { director.wake(clock) }
        case "n": renderer.now.wantedNorth = renderer.now.wantedNorth == nil ? 1 : nil
        case "w": let kinds: [(Double, Double)?] = [nil, (0, 0), (0.6, 0.25), (1, 1)]; let k = kinds.firstIndex { $0?.1 == renderer.now.wanted?.1 && ($0 == nil) == (renderer.now.wanted == nil) } ?? 0; renderer.now.wanted = kinds[(k + 1) % kinds.count]
        case let n where n.count == 1 && "123456789".contains(n): let hours = [6.5, 8.75, 10, 12, 15 + 1 / 3.0, 17, 19, 22, 2]; isNow = false; flying = false; renderer.now.seconds = hours[Int(n)! - 1] * 3600; renderer.jumped = true; director.tellTime(4)
        case "\u{1b}": if window!.styleMask.contains(.fullScreen) { window!.toggleFullScreen(nil) } else { NSApp.terminate(nil) }; default: break }
    }
    override func keyUp(with e: NSEvent) { held.remove(e.keyCode) }
    override func mouseMoved(with e: NSEvent) { let p = convert(e.locationInWindow, from: nil), v = renderer.view(Float(bounds.width / bounds.height)); pointer = [v.x + Float(p.x / bounds.width) * v.z, v.y + Float(1 - p.y / bounds.height) * v.w]; moved = CACurrentMediaTime(); if noPointer { NSCursor.unhide(); noPointer = false }; director.wake(clock) }
    override func mouseExited(with e: NSEvent) { pointer = nil }
    override func updateTrackingAreas() { trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)) }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        let t = CACurrentMediaTime(), dt = min(0.1, t - wasAt); wasAt = t; clock += Float(dt); let way = held.contains(124) ? 1.0 : held.contains(123) ? -1.0 : flying ? 1.0 : 0
        let days = held.contains(126) ? 1 : held.contains(125) ? -1 : 0; if days != 0 { isNow = false; ran += dt * 9; while ran >= 1 { ran -= 1; renderer.now.days += days }; director.tellTime(3) } else { ran = 1 }
        if way != 0 { isNow = false; let up = renderer.now.sun.up, most = up > -9 && up < 7 ? 900.0 : 3600.0; speed += (most - speed) * min(1, dt * 1.5); renderer.now.add(way * speed * dt); director.tellTime(3) } else { speed = 0; if isNow { renderer.now.set(Date()) } else { renderer.now.add(dt) } }
        if camera && t - moved > 10 && way == 0 { director.rest(clock); if !noPointer && window?.isKeyWindow == true && t - moved < 100 { NSCursor.hide(); noPointer = true } }
        if trying > 0 { drawn += 1; if clock > Float(trying) { print("\(drawn) frames in \(trying) s, \(currentDrawable?.texture.width ?? 0) × \(currentDrawable?.texture.height ?? 0)"); exit(0) } }; guard let drawable = currentDrawable, let buffer = renderer.queue.makeCommandBuffer() else { return }; renderer.step(Float(dt)); director.step(clock, Float(dt), pointer: director.alone ? nil : pointer); renderer.draw(drawable.texture, scale: min(1, 3200 / Float(drawable.texture.width)), buffer); buffer.present(drawable); buffer.commit()
    }
}
final class App: NSObject, NSApplicationDelegate { func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true } }
let app = NSApplication.shared, delegate = App(); app.delegate = delegate; app.setActivationPolicy(trying > 0 ? .accessory : .regular)
let menu = NSMenu(), first = NSMenuItem(); menu.addItem(first); first.submenu = NSMenu(); let whole = first.submenu!.addItem(withTitle: "Whole Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"); whole.keyEquivalentModifierMask = [.command, .control]; first.submenu!.addItem(withTitle: "Quit Little Hours", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); app.mainMenu = menu
let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false); window.title = "Little Hours"; window.titlebarAppearsTransparent = true; window.backgroundColor = .black; window.collectionBehavior = [.fullScreenPrimary]; window.contentMinSize = NSSize(width: 640, height: 360)
let view = View(frame: window.contentView!.bounds, device: device); view.colorPixelFormat = .bgra8Unorm; (view.layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB); view.framebufferOnly = false; view.delegate = view; window.contentView = view; window.acceptsMouseMovedEvents = true; window.center(); if trying > 0 { window.alphaValue = 0.02; window.ignoresMouseEvents = true; window.orderFrontRegardless() } else { window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view); app.activate(ignoringOtherApps: true) }; director.tellTime(7); app.run()
