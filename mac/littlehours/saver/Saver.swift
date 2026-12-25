// Little Hours as a screen saver: a view for each screen, the same village in all of them, each with a camera of its own.
//
// What a screen saver of one's own has to live with: macOS shows it in a process of its own (legacyScreenSaver), does not
// always say when it is over, and may ask for a new view without having let go of the last one. So what is large is there once
// for all views (World), it is let go when nobody draws, and the process ends itself when the screen saver has.
import IOKit.ps
import Metal
import QuartzCore
import ScreenSaver

// What can be chosen, under Options in System Settings
struct Wishes {
    var visits = true, tells = true, hours = 1, pace = 0, season = 0, weather = 0
    static let paces: [(String, Double)] = [("as it does outside", 1), ("a day in two hours", 12), ("a day in half an hour", 48), ("a day in ten minutes", 144)]
    static let seasons = ["as it is outside", "winter", "spring", "summer", "autumn"], clocks = ["never", "now and then", "always"]
    static let weathers: [(String, (cloudy: Double, snowing: Double)?)] = [("as it comes", nil), ("clear", (0, 0)), ("a little snow, or rain", (0.6, 0.25)), ("much of it", (1, 0.9))]
    static var kept: UserDefaults? { ScreenSaverDefaults(forModuleWithName: "se.nova68.littlehours.saver") }
    static func read() -> Wishes {
        var w = Wishes(); guard let d = kept else { return w }; d.register(defaults: ["visits": true, "tells": true, "hours": 1]); func one(_ k: String, _ n: Int) -> Int { min(n - 1, max(0, d.integer(forKey: k))) }
        w.visits = d.bool(forKey: "visits"); w.tells = d.bool(forKey: "tells"); w.hours = one("hours", clocks.count); w.pace = one("pace", paces.count); w.season = one("season", seasons.count); w.weather = one("weather", weathers.count); return w
    }
    func keep() { guard let d = Wishes.kept else { return }; d.set(visits, forKey: "visits"); d.set(tells, forKey: "tells"); d.set(hours, forKey: "hours"); d.set(pace, forKey: "pace"); d.set(season, forKey: "season"); d.set(weather, forKey: "weather"); d.synchronize() }
}

// The village: read once, in the background, and shared by the views
final class World {
    let device: MTLDevice, scenes: Scenes, life: Life, shaders: String
    static private(set) var here: World?; private static var waiting: [(World?) -> Void] = [], reading = false, drawing = 0
    private init(_ folder: URL, _ now: Almanac) throws {
        guard let d = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }; device = d; shaders = try String(contentsOf: folder.appendingPathComponent("shaders.metal"), encoding: .utf8)
        scenes = try Scenes(d, folder, now); life = Life(scenes, texts: folder); life.turn(now.season)
    }
    static func ask(_ now: Almanac, _ then: @escaping (World?) -> Void) {
        if let here { then(here); return }; waiting.append(then); if reading { return }; reading = true; let folder = Bundle(for: LittleHoursView.self).resourceURL!.appendingPathComponent("village")
        DispatchQueue.global(qos: .userInitiated).async { var w: World?; do { w = try World(folder, now) } catch { NSLog("Little Hours: \(error)") }; DispatchQueue.main.async { here = w; reading = false; let all = waiting; waiting = []; all.forEach { $0(w) } } }
    }
    static func begins() { drawing += 1 }
    static func ends() { drawing = max(0, drawing - 1); if drawing == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if drawing == 0 { here = nil } } } }
}

@objc(LittleHoursView) final class LittleHoursView: ScreenSaverView {
    private var world: World?, renderer: Renderer?, director: Director?, link: CADisplayLink?, sheet: Sheet?, wishes = Wishes(), base = Almanac(), began = Date(), going = false, wasAt = 0.0, clock: Float = 0, drawn = 0, calm = false
    private let flight = DispatchSemaphore(value: 2); private var metal: CAMetalLayer { layer as! CAMetalLayer }
    private var small: Bool { isPreview || bounds.width < 500 }                                              // (isPreview alone is not always true to its name)

    override init?(frame: NSRect, isPreview: Bool) { super.init(frame: frame, isPreview: isPreview); setUp() }
    required init?(coder: NSCoder) { super.init(coder: coder); setUp() }
    private func setUp() { wantsLayer = true; animationTimeInterval = 1; let d = DistributedNotificationCenter.default(); for n in ["com.apple.screensaver.willstop", "com.apple.screensaver.didstop"] { d.addObserver(self, selector: #selector(over(_:)), name: NSNotification.Name(n), object: nil) } }
    override func makeBackingLayer() -> CALayer { let l = CAMetalLayer(); l.device = MTLCreateSystemDefaultDevice(); l.pixelFormat = .bgra8Unorm; l.framebufferOnly = false; l.colorspace = CGColorSpace(name: CGColorSpace.sRGB); l.backgroundColor = CGColor(gray: 0, alpha: 1); l.isOpaque = true; return l }
    override var isOpaque: Bool { true }
    override func draw(_ r: NSRect) {}
    // (it goes by the screen's own pace, `frame`; once a second this sees to it that it does)
    override func animateOneFrame() { if going && renderer != nil && CACurrentMediaTime() - wasAt > 1.5 { run() } }

    // ── It begins, and it ends ──
    override func startAnimation() {
        super.startAnimation(); if going { return }; going = true; World.begins(); wishes = Wishes.read(); began = Date(); clock = 0; base = Almanac(); base.set(began); if wishes.season > 0, let s = Season(rawValue: wishes.season - 1), base.season != s { base.visit(s, forward: true) }
        World.ask(base) { [weak self] w in
            guard let self, self.going else { return }; guard let w else { self.sorry(); return }; self.world = w
            do { let r = try Renderer(w.device, w.scenes, w.life, shaders: w.shaders); r.fade = 0; r.now = self.time(); let d = Director(w.life, r); d.visits = self.wishes.visits; d.tells = self.wishes.tells; d.hours = Director.Hour(rawValue: self.wishes.hours) ?? .sometimes; if self.wishes.hours > 0 { d.tellTime(10) }; self.renderer = r; self.director = d; self.wasAt = CACurrentMediaTime(); self.run() } catch { NSLog("Little Hours: \(error)"); self.sorry() }
        }
    }
    override func stopAnimation() { super.stopAnimation(); halt() }
    private func halt() { guard going else { return }; going = false; link?.invalidate(); link = nil; renderer = nil; director = nil; world = nil; World.ends() }
    // The screen saver is over: macOS does not always end what showed it, and then it would go on behind everything
    @objc private func over(_ n: Notification) { let whole = !small && going; halt(); if whole && (Bundle.main.bundleIdentifier ?? "").contains("legacyScreenSaver") { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { exit(0) } } }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window == nil { link?.invalidate(); link = nil } else if going && renderer != nil && link == nil { run() } }
    private func run() {
        link?.invalidate(); link = nil; guard window != nil else { return }; calm = LittleHoursView.sparing; let l = displayLink(target: self, selector: #selector(frame(_:))); l.preferredFrameRateRange = calm ? CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30) : CAFrameRateRange(minimum: 40, maximum: 60, preferred: 60); l.add(to: .main, forMode: .common); link = l
    }
    // On the battery, or when the Mac is hot or is to save: half as many pictures, and worked out smaller
    private static var sparing: Bool { let p = ProcessInfo.processInfo; if p.isLowPowerModeEnabled || p.thermalState == .serious || p.thermalState == .critical { return true }; guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let s = IOPSGetProvidingPowerSourceType(i)?.takeUnretainedValue() else { return false }; return (s as String) == kIOPSBatteryPowerValue }

    // ── Each picture ──
    private func time() -> Almanac { var n = base; n.latitude = world?.life.latitude ?? 59; n.add(Date().timeIntervalSince(began) * Wishes.paces[wishes.pace].1); n.wanted = Wishes.weathers[wishes.weather].1.map { ($0.cloudy, $0.snowing) }; return n }
    @objc private func frame(_ l: CADisplayLink) {
        guard going, let renderer, let director else { return }; let t = CACurrentMediaTime(), dt = Float(min(0.1, t - wasAt)); wasAt = t; let s = window?.backingScaleFactor ?? 2, size = CGSize(width: max(64, (bounds.width * s).rounded()), height: max(36, (bounds.height * s).rounded())); if metal.drawableSize != size { metal.drawableSize = size; metal.contentsScale = s }
        guard flight.wait(timeout: .now()) == .success else { return }; guard let to = metal.nextDrawable(), let b = renderer.queue.makeCommandBuffer() else { flight.signal(); return }
        clock += dt; renderer.now = time(); renderer.fade = min(1, renderer.fade + dt / 2.2); renderer.step(dt); director.step(clock, dt, pointer: nil); if small { renderer.words = [] }
        let flight = self.flight; b.addCompletedHandler { _ in flight.signal() }; renderer.draw(to.texture, scale: min(1, (calm ? 1920 : 3000) / Float(to.texture.width)), b); b.present(to); b.commit(); drawn += 1; if drawn % 3600 == 0 && LittleHoursView.sparing != calm { run() }
    }
    private func sorry() { let l = NSTextField(labelWithString: "Little Hours could not find its village."); l.textColor = .gray; l.frame = NSRect(x: 24, y: 20, width: 400, height: 24); addSubview(l) }

    // ── Options ──
    override var hasConfigureSheet: Bool { true }
    override var configureSheet: NSWindow? { let s = Sheet(Wishes.read()) { [weak self] in guard let self, self.going else { return }; self.halt(); self.startAnimation() }; sheet = s; return s.window }

    // (for a trial, without a screen saver being on: how it goes, and a picture of it)
    @objc func trial() -> String { "\(drawn) pictures, \(Int(metal.drawableSize.width)) × \(Int(metal.drawableSize.height)), \(renderer.map { $0.now.told + ", " + $0.scene.told.scene } ?? "not running"), the village is \(World.here == nil ? "not " : "")here" }
    @objc func picture(_ path: String) {
        guard let renderer, let world else { return }; let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1280, height: Int(1280 * bounds.height / bounds.width), mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = world.device.makeTexture(descriptor: d)!, b = renderer.queue.makeCommandBuffer()!; renderer.draw(t, scale: 1, b); b.commit(); b.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: t.width * t.height * 4); t.getBytes(&bytes, bytesPerRow: t.width * 4, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0); let c = CGContext(data: &bytes, width: t.width, height: t.height, bitsPerComponent: 8, bytesPerRow: t.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; try? NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}

// The sheet with what can be chosen
final class Sheet: NSObject {
    let window: NSWindow; private var wishes: Wishes; private let done: () -> Void; private var lists: [NSPopUpButton] = []
    private let visits = NSButton(checkboxWithTitle: "The camera goes to somebody now and then", target: nil, action: nil), tells = NSButton(checkboxWithTitle: "It is told what they are doing", target: nil, action: nil)
    init(_ wishes: Wishes, _ done: @escaping () -> Void) {
        self.wishes = wishes; self.done = done; window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300), styleMask: [.titled], backing: .buffered, defer: true); super.init(); window.title = "Little Hours"; visits.state = wishes.visits ? .on : .off; tells.state = wishes.tells ? .on : .off
        func list(_ all: [String], _ k: Int) -> NSPopUpButton { let p = NSPopUpButton(); p.addItems(withTitles: all); p.selectItem(at: k); lists.append(p); return p }; func word(_ s: String) -> NSTextField { NSTextField(labelWithString: s) }
        let title = word("Little Hours"); title.font = .systemFont(ofSize: 17, weight: .semibold); let about = NSTextField(wrappingLabelWithString: "A small village that lives by the clock and by the year. Most of the time nothing happens there."); about.textColor = .secondaryLabelColor; about.preferredMaxLayoutWidth = 390
        let grid = NSGridView(views: [[word("Time goes"), list(Wishes.paces.map { $0.0 }, wishes.pace)], [word("The season is"), list(Wishes.seasons, wishes.season)], [word("The weather is"), list(Wishes.weathers.map { $0.0 }, wishes.weather)], [word("Day and hour are shown"), list(Wishes.clocks, wishes.hours)]]); grid.column(at: 0).xPlacement = .trailing; grid.rowSpacing = 8; grid.rowAlignment = .firstBaseline
        let ok = NSButton(title: "OK", target: self, action: #selector(keep)), no = NSButton(title: "Cancel", target: self, action: #selector(leave)); ok.keyEquivalent = "\r"; no.keyEquivalent = "\u{1b}"; let room = NSView(); room.setContentHuggingPriority(.defaultLow, for: .horizontal); let buttons = NSStackView(views: [room, no, ok])
        let all = NSStackView(views: [title, about, grid, visits, tells, buttons]); all.orientation = .vertical; all.alignment = .leading; all.spacing = 12; all.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 18, right: 24); window.contentView = all; buttons.widthAnchor.constraint(equalToConstant: 392).isActive = true; window.setContentSize(NSSize(width: 440, height: all.fittingSize.height))
    }
    @objc private func keep() { wishes.visits = visits.state == .on; wishes.tells = tells.state == .on; wishes.pace = lists[0].indexOfSelectedItem; wishes.season = lists[1].indexOfSelectedItem; wishes.weather = lists[2].indexOfSelectedItem; wishes.hours = lists[3].indexOfSelectedItem; wishes.keep(); leave(); done() }
    @objc private func leave() { if let p = window.sheetParent { p.endSheet(window) } else { NSApp.endSheet(window); window.orderOut(nil) } }
}
