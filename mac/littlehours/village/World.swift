// What the screen saver and the desktop have in common: what one can wish for, what time it is in the village, the village
// itself, which is read once and shared by all who show it, and the view that shows it.
import AppKit
import IOKit.ps
import Metal
import QuartzCore

struct Wishes: Equatable {
    var visits = true, tells = true, hours = 1, pace = 0, season = 0, weather = 0
    static let paces: [(String, Double)] = [("as it does outside", 1), ("a day in two hours", 12), ("a day in half an hour", 48), ("a day in ten minutes", 144)]
    static let seasons = ["as it is outside", "winter", "spring", "summer", "autumn"], clocks = ["never", "now and then", "always"]
    static let weathers: [(String, (cloudy: Double, snowing: Double)?)] = [("as it comes", nil), ("clear", (0, 0)), ("a little snow, or rain", (0.6, 0.25)), ("much of it", (1, 0.9))]
    // (unless something else has been chosen, it is as `first` says)
    static func read(_ d: UserDefaults?, _ first: Wishes = Wishes()) -> Wishes {
        var w = first; guard let d else { return w }; d.register(defaults: ["visits": first.visits, "tells": first.tells, "hours": first.hours]); func one(_ k: String, _ n: Int) -> Int { min(n - 1, max(0, d.integer(forKey: k))) }
        w.visits = d.bool(forKey: "visits"); w.tells = d.bool(forKey: "tells"); w.hours = one("hours", clocks.count); w.pace = one("pace", paces.count); w.season = one("season", seasons.count); w.weather = one("weather", weathers.count); return w
    }
    func keep(_ d: UserDefaults?) { guard let d else { return }; d.set(visits, forKey: "visits"); d.set(tells, forKey: "tells"); d.set(hours, forKey: "hours"); d.set(pace, forKey: "pace"); d.set(season, forKey: "season"); d.set(weather, forKey: "weather"); d.synchronize() }
}

// What time it is there: as it is outside, or as it is wished
final class Clock {
    private(set) var wishes: Wishes; private var base = Almanac(), began = Date()
    init(_ w: Wishes) { wishes = w; start() }
    private func start() { began = Date(); base = Almanac(); base.set(began); if let s = Season(rawValue: wishes.season - 1), base.season != s { base.visit(s, forward: true) } }
    func wish(_ w: Wishes) { let n = now(), again = w.season != wishes.season || w.pace == 0 && wishes.pace != 0, other = w.pace != wishes.pace; wishes = w; if again { start() } else if other { base = n; began = Date() } }
    func now(_ latitude: Double = 59) -> Almanac {
        var n = base; if wishes.pace == 0 && wishes.season == 0 { n.set(Date()) } else { n.add(Date().timeIntervalSince(began) * Wishes.paces[wishes.pace].1) }
        // a season that is wished for does not pass: after ten days they come again
        if let s = Season(rawValue: wishes.season - 1) { n.days = base.days + (n.days - base.days) % 10; if n.season != s { n.days = base.days } }
        n.latitude = latitude; n.wanted = Wishes.weathers[wishes.weather].1.map { ($0.cloudy, $0.snowing) }; return n
    }
}

// The village: read once, in the background, and let go when nobody shows it
final class World {
    let device: MTLDevice, scenes: Scenes, life: Life, shaders: String
    static private(set) var here: World?; private static var waiting: [(World?) -> Void] = [], reading = false, showing = 0
    private init(_ folder: URL, _ now: Almanac) throws {
        guard let d = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }; device = d; shaders = try String(contentsOf: folder.appendingPathComponent("shaders.metal"), encoding: .utf8)
        scenes = try Scenes(d, folder, now); life = Life(scenes, texts: folder); life.turn(now.season, now)
    }
    static func ask(_ folder: URL, _ now: Almanac, _ then: @escaping (World?) -> Void) {
        if let here { then(here); return }; waiting.append(then); if reading { return }; reading = true
        DispatchQueue.global(qos: .userInitiated).async { var w: World?; do { w = try World(folder, now) } catch { NSLog("Little Hours: \(error)") }; malloc_zone_pressure_relief(nil, 0); DispatchQueue.main.async { here = w; reading = false; let all = waiting; waiting = []; all.forEach { $0(w) }; if showing == 0 { here = nil } } }
    }
    static func begins() { showing += 1 }
    static func ends() { showing = max(0, showing - 1); if showing == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if showing == 0 && !reading { here = nil; malloc_zone_pressure_relief(nil, 0) } } } }
}

// It is shown at the screen's own pace
final class VillageView: NSView {
    // How: the widest picture that is made, and how wide it is worked out (when there is to be saved, too), how many pictures a second
    struct Manner { var widest: CGFloat = 1e9, worked: Float = 3000, saving: Float = 1920, fast: Float = 60, slow: Float = 30, words = true, fades = true, rests = false, lights: Float = 14 }                          // (lights: how often a second the light is worked out)
    private enum Pace { case fast, slow, still }
    let folder: URL, clock: Clock, manner: Manner; private var world: World?, link: CADisplayLink?, timer: Timer?, pace = Pace.fast, holds = false, wasAt = 0.0, t: Float = 0, hiddenAt = 0; private(set) var renderer: Renderer?, director: Director?, going = false, unseen = false, drawn = 0
    private let flight = DispatchSemaphore(value: 2), spentLock = NSLock(); private var spent = 0.0; private var metal: CAMetalLayer { layer as! CAMetalLayer }
    var still = false { didSet { if still != oldValue && renderer != nil && !unseen { run() } } }; var pointer: (() -> CGPoint?)?, pointed: ((Director.Pointed?, CGPoint) -> Void)?, first: (() -> Void)?, failed: (() -> Void)?, margins: (top: CGFloat, bottom: CGFloat) = (0, 0)                      // (pointer: where the mouse is, 0 – 1 from the top left; pointed: at whom, and where they are; margins: what the menu bar and the Dock cover, in parts of the height)

    init(_ frame: NSRect, _ folder: URL, _ clock: Clock, _ manner: Manner) { self.folder = folder; self.clock = clock; self.manner = manner; super.init(frame: frame); wantsLayer = true; for n in [NSNotification.Name.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification] { NotificationCenter.default.addObserver(self, selector: #selector(power), name: n, object: nil) } }
    required init?(coder: NSCoder) { fatalError() }
    override func makeBackingLayer() -> CALayer { let l = CAMetalLayer(); l.device = MTLCreateSystemDefaultDevice(); l.pixelFormat = .bgra8Unorm; l.framebufferOnly = false; l.colorspace = CGColorSpace(name: CGColorSpace.sRGB); l.backgroundColor = CGColor(gray: 0, alpha: 1); l.isOpaque = true; return l }
    override var isOpaque: Bool { true }

    // ── It begins, and it ends ──
    func begin() { guard !going else { return }; going = true; unseen = false; t = 0; fetch(manner.fades) }
    func end() { going = false; drop() }
    private func fetch(_ dark: Bool) {
        if holds { return }; holds = true; World.begins()
        World.ask(folder, clock.now()) { [weak self] w in
            guard let self, self.holds, self.renderer == nil else { return }; guard let w else { self.failed?(); return }
            do { let r = try Renderer(w.device, w.scenes, w.life, shaders: w.shaders); r.fade = dark ? 0 : 1; r.relit = 1 / self.manner.lights; r.now = self.clock.now(w.life.latitude); let d = Director(w.life, r); self.world = w; self.renderer = r; self.director = d; self.wish(); if self.clock.wishes.hours > 0 { d.tellTime(10) }; self.wasAt = CACurrentMediaTime(); if !self.unseen { self.run() } } catch { NSLog("Little Hours: \(error)"); self.failed?() }
        }
    }
    private func drop() { halt(); renderer = nil; director = nil; world = nil; if holds { holds = false; World.ends() } }
    private func halt() { link?.invalidate(); link = nil; timer?.invalidate(); timer = nil }
    // Nobody can see it: nothing is drawn, and after a while the village is let go. The last picture stays until there is another
    func seen(_ s: Bool) {
        guard going, s == unseen else { return }; unseen = !s; hiddenAt += 1; let k = hiddenAt; if unseen { halt(); DispatchQueue.main.asyncAfter(deadline: .now() + 90) { [weak self] in if let self, self.unseen, self.hiddenAt == k { self.drop() } } } else if let renderer { renderer.jumped = true; run() } else { fetch(false) }
    }
    // What is wished for has been changed: from now on it is so
    func wish(jump: Bool = false) { guard let director else { return }; let w = clock.wishes; director.visits = w.visits; director.tells = w.tells; director.hours = Director.Hour(rawValue: w.hours) ?? .sometimes; if jump { renderer?.jumped = true; director.home(); if w.hours > 0 { director.tellTime(8) }; if pace == .still { picture() } } }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window == nil { halt() } else if going && renderer != nil && !unseen { run() } }

    // ── How often ──
    // On the battery, or when the Mac is hot or is to save: half as many pictures, worked out smaller; or it stands still, with a new picture now and then
    private var wanted: Pace {
        if still { return .still }; let p = ProcessInfo.processInfo; if p.isLowPowerModeEnabled || p.thermalState == .serious || p.thermalState == .critical { return manner.rests ? .still : .slow }
        guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let s = IOPSGetProvidingPowerSourceType(i)?.takeUnretainedValue() else { return .fast }; return (s as String) == kIOPSBatteryPowerValue ? .slow : .fast
    }
    @objc private func power() { DispatchQueue.main.async { [self] in if renderer != nil && !unseen && wanted != pace { run() } } }
    private func run() {
        halt(); guard window != nil, let renderer else { return }; pace = wanted; renderer.patient = pace == .still; wasAt = CACurrentMediaTime()
        if pace == .still { picture(); let c = Timer(timeInterval: 20, repeats: true) { [weak self] _ in guard let self else { return }; if self.wanted == .still { self.picture() } else { self.run() } }; c.tolerance = 4; RunLoop.main.add(c, forMode: .common); timer = c; return }
        let l = displayLink(target: self, selector: #selector(tick(_:))), f = pace == .fast ? manner.fast : manner.slow; l.preferredFrameRateRange = CAFrameRateRange(minimum: f * 0.66, maximum: f, preferred: f); l.add(to: .main, forMode: .common); link = l
    }
    // (does it go? once a second, for a screen saver)
    func look() { if going && !unseen && renderer != nil && pace != .still && CACurrentMediaTime() - wasAt > 1.5 { run() } }

    // ── Each picture ──
    @objc private func tick(_ l: CADisplayLink) { picture(); if drawn % 600 == 0 && wanted != pace { run() } }
    private func picture() {
        guard going, !unseen, let renderer, let director else { return }; let at = CACurrentMediaTime(), gap = at - wasAt; wasAt = at; let dt: Float = pace == .still ? 3 : Float(min(0.1, gap)); if pace == .still || gap > 30 { renderer.jumped = true }
        let s = window?.backingScaleFactor ?? 2, wide = max(64, min(manner.widest, bounds.width * s)), size = CGSize(width: wide.rounded(), height: max(36, (wide * bounds.height / max(1, bounds.width)).rounded())); if metal.drawableSize != size { metal.drawableSize = size }
        guard flight.wait(timeout: .now()) == .success else { return }; guard let to = metal.nextDrawable(), let b = renderer.queue.makeCommandBuffer() else { flight.signal(); return }
        t += dt; renderer.now = clock.now(world?.life.latitude ?? 59); renderer.fade = pace == .still ? 1 : min(1, renderer.fade + dt / 2.2); renderer.step(dt); director.step(t, dt, pointer: nil); if let pointed { let v = renderer.view(Float(size.width / size.height)), w = director.pointed(pointer?().map { [v.x + Float($0.x) * v.z, v.y + Float($0.y) * v.w] }); pointed(w, w.map { CGPoint(x: CGFloat(($0.x - v.x) / v.z), y: CGFloat(($0.y - v.y) / v.w)) } ?? .zero) }; if manner.words { director.hour.at.y = Float(margins.top) + 0.012; director.caption.at.y = min(0.945, 1 - Float(margins.bottom) - 0.03) } else { renderer.words = [] }
        b.addCompletedHandler { [weak self, flight] b in flight.signal(); if let self { self.spentLock.lock(); self.spent += b.gpuEndTime - b.gpuStartTime; self.spentLock.unlock() } }; renderer.draw(to.texture, scale: min(1, (pace == .slow ? manner.saving : manner.worked) / Float(to.texture.width)), b); b.present(to); b.commit(); drawn += 1; if let f = first { first = nil; b.waitUntilScheduled(); f() }
    }

    // (for a trial: how it goes, and a picture of it)
    var told: String { spentLock.lock(); let s = spent; spentLock.unlock(); return "\(drawn) pictures, \(Int(metal.drawableSize.width)) × \(Int(metal.drawableSize.height)), \(String(format: "%.1f", s * 1000 / Double(max(1, drawn)))) ms each, \(renderer.map { "\($0.now.told), \($0.scene.told.scene)" } ?? "not running"), \(pace)\(unseen ? ", unseen" : ""), the village is \(World.here == nil ? "not " : "")here" }
    func save(_ path: String) {
        guard let renderer, let world else { return }; let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1280, height: Int(1280 * bounds.height / bounds.width), mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = world.device.makeTexture(descriptor: d)!, b = renderer.queue.makeCommandBuffer()!; renderer.draw(t, scale: 1, b); b.commit(); b.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: t.width * t.height * 4); t.getBytes(&bytes, bytesPerRow: t.width * 4, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0); let c = CGContext(data: &bytes, width: t.width, height: t.height, bitsPerComponent: 8, bytesPerRow: t.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; try? NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
