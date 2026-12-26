// The village in a window, where one can point at it and let time fly
import AppKit
import MetalKit

// The village and what draws it, by itself
final class Playing {
    let device: MTLDevice, scenes: Scenes, life: Life, renderer: Renderer, director: Director
    init(_ begins: Almanac, _ folder: URL, scenes other: URL? = nil) throws {
        guard let d = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }; device = d; scenes = try Scenes(d, other ?? folder, begins); life = Life(scenes, texts: folder); life.turn(begins.season, begins)
        renderer = try Renderer(d, scenes, life, shaders: String(contentsOf: folder.appendingPathComponent("shaders.metal"), encoding: .utf8)); director = Director(life, renderer); renderer.now = begins; renderer.now.latitude = life.latitude
    }
}

final class View: MTKView, MTKViewDelegate {
    let play: Playing; private var renderer: Renderer { play.renderer }; private var director: Director { play.director }
    init(_ frame: NSRect, _ play: Playing) { self.play = play; super.init(frame: frame, device: play.device); colorPixelFormat = .bgra8Unorm; (layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB); framebufferOnly = false; delegate = self }
    required init(coder: NSCoder) { fatalError() }
    var sound: Sound?; var held: Set<UInt16> = [], flying = false, speed = 0.0, isNow = true, wasAt = CACurrentMediaTime(), moved = CACurrentMediaTime() - 100, pointer: SIMD2<Float>?, clock: Float = 0, camera = true, noPointer = false, drawn = 0, ran = 1.0
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with e: NSEvent) {
        guard !e.modifierFlags.contains(.command) else { return super.keyDown(with: e) }; held.insert(e.keyCode); if e.isARepeat { return }
        switch e.charactersIgnoringModifiers?.lowercased() ?? "" { case "f": flying.toggle(); case " ", "\r": flying = false; isNow = true; renderer.now.set(Date()); renderer.jumped = true; director.tellTime(4)
        case "s": var n = renderer.now; n.visit(Season(rawValue: (n.season.rawValue + 1) % 4)!, forward: true); renderer.now = n; isNow = false; flying = false; director.tellTime(6)
        case "c": camera.toggle(); if camera { moved = 0 } else { director.wake(clock) }
        case "n": renderer.now.wantedNorth = renderer.now.wantedNorth == nil ? 1 : nil
        case "m": if let sound { window?.title = sound.toggle() ? "Little Hours" : "Little Hours (no sound)" }
        case "w": let kinds: [(Double, Double)?] = [nil, (0, 0), (0.6, 0.25), (1, 1)]; let k = kinds.firstIndex { $0?.1 == renderer.now.wanted?.1 && ($0 == nil) == (renderer.now.wanted == nil) } ?? 0; renderer.now.wanted = kinds[(k + 1) % kinds.count]
        case let n where n.count == 1 && "123456789".contains(n): let hours = [6.5, 8.75, 10, 12, 15 + 1 / 3.0, 17, 19, 22, 2]; isNow = false; flying = false; renderer.now.seconds = hours[Int(n)! - 1] * 3600; renderer.jumped = true; director.tellTime(4)
        case "\u{1b}": if window!.styleMask.contains(.fullScreen) { window!.toggleFullScreen(nil) } else { window!.close() }; default: break }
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
        if trying > 0 { drawn += 1; if clock > Float(trying) && !arguments.contains("--desktop") { print("\(drawn) frames in \(trying) s, \(currentDrawable?.texture.width ?? 0) × \(currentDrawable?.texture.height ?? 0)\(sound.map { ", the sound \($0.running ? "running" : "not running"), \($0.rendered) samples made" } ?? "")"); exit(0) } }; guard let drawable = currentDrawable, let buffer = renderer.queue.makeCommandBuffer() else { return }; renderer.step(Float(dt)); director.step(clock, Float(dt), pointer: director.alone ? nil : pointer); sound?.update(Moment(renderer.now, bangs: renderer.bangs, steady: way == 0 && days == 0)); renderer.draw(drawable.texture, scale: min(1, 3200 / Float(drawable.texture.width)), buffer); buffer.present(drawable); buffer.commit()
    }
}

final class Window: NSObject, NSWindowDelegate {
    let window: NSWindow, view: View; private let closed: () -> Void
    init(_ play: Playing, _ closed: @escaping () -> Void) {
        self.closed = closed; window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false); view = View(window.contentView!.bounds, play); super.init()
        if trying == 0 || arguments.contains("--hear") { view.sound = Sound(volume: trying > 0 ? 0 : 0.7) }; window.title = view.sound != nil && !Sound.on ? "Little Hours (no sound)" : "Little Hours"; window.isReleasedWhenClosed = false; window.titlebarAppearsTransparent = true; window.backgroundColor = .black; window.collectionBehavior = [.fullScreenPrimary]; window.contentMinSize = NSSize(width: 640, height: 360); window.contentView = view; window.acceptsMouseMovedEvents = true; window.delegate = self; window.center(); play.director.tellTime(7)
        if trying > 0 { window.alphaValue = 0.02; window.ignoresMouseEvents = true; window.orderFrontRegardless() } else { window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view) }
    }
    func windowWillClose(_ n: Notification) { view.sound?.stop(); view.sound = nil; view.isPaused = true; view.delegate = nil; if view.noPointer { NSCursor.unhide(); view.noPointer = false }; DispatchQueue.main.async { self.closed() } }
}
