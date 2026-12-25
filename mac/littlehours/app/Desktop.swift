// The village as the desktop: a window for each screen, above the wallpaper and below the icons, that the mouse goes through.
// The wallpaper is as it was: when the village is not on the desktop, there it is. A small house in the menu bar has what can
// be chosen.
//
// It is there all day, so it is to cost little: thirty pictures a second, none when windows cover all of it, fewer and smaller
// on the battery, and one now and then when the Mac is to save, or when that is wished for.
import AppKit
import ServiceManagement

final class Desktop: NSObject, NSMenuDelegate {
    private struct Screen { let window: NSWindow, village: VillageView, strip: CAGradientLayer, label: Label }
    static var kept: UserDefaults { UserDefaults.standard }; static var wasOn: Bool { get { kept.bool(forKey: "desktop") } set { kept.set(newValue, forKey: "desktop") } }
    private var screens: [CGDirectDisplayID: Screen] = [:], item: NSStatusItem?, timer: Timer?, clock = Clock(Desktop.read()); private let folder: URL, open: () -> Void; private(set) var on = false
    static let manner = VillageView.Manner(widest: 3200, worked: 3200, saving: 1920, fast: 30, slow: 20, words: true, fades: false, rests: true, lights: 7)
    private var still: Bool { get { Desktop.kept.bool(forKey: "still") } set { Desktop.kept.set(newValue, forKey: "still") } }
    private var points: Bool { get { Desktop.kept.object(forKey: "points") as? Bool ?? true } set { Desktop.kept.set(newValue, forKey: "points") } }
    // (behind windows and icons it is calmer: the camera stays where it is, and the menu bar has a clock)
    private static func read() -> Wishes { Wishes.read(kept, Wishes(visits: false, tells: true, hours: 0)) }
    init(_ folder: URL, open: @escaping () -> Void) { self.folder = folder; self.open = open; super.init(); NotificationCenter.default.addObserver(self, selector: #selector(changed), name: NSApplication.didChangeScreenParametersNotification, object: nil); NotificationCenter.default.addObserver(self, selector: #selector(covered(_:)), name: NSWindow.didChangeOcclusionStateNotification, object: nil) }

    // ── There, or not ──
    func show() {
        guard !on else { return }; on = true; clock = Clock(Desktop.read()); let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength); i.button?.image = NSImage(systemSymbolName: "house.lodge.fill", accessibilityDescription: "Little Hours") ?? NSImage(systemSymbolName: "house.fill", accessibilityDescription: "Little Hours"); i.button?.image?.isTemplate = true; let m = NSMenu(); m.delegate = self; m.autoenablesItems = false; i.menu = m; item = i
        settle(); let t = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.menuBar() }; t.tolerance = 1; RunLoop.main.add(t, forMode: .common); timer = t
    }
    func hide() { guard on else { return }; on = false; timer?.invalidate(); timer = nil; if let item { NSStatusBar.system.removeStatusItem(item) }; item = nil; for s in screens.values { leave(s) }; screens = [:] }
    private func leave(_ s: Screen) { NSAnimationContext.runAnimationGroup({ $0.duration = 1.2; s.window.animator().alphaValue = 0 }, completionHandler: { s.village.end(); s.window.orderOut(nil) }) }
    // A window for each screen there is, as large as it is
    private func settle() {
        var here: Set<CGDirectDisplayID> = []; for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { continue }; here.insert(id); let s = screens[id] ?? make(screen); screens[id] = s; if s.window.frame != screen.frame { s.window.setFrame(screen.frame, display: true) }
            let h = max(1, screen.frame.height); s.village.margins = ((screen.frame.maxY - screen.visibleFrame.maxY) / h, (screen.visibleFrame.minY - screen.frame.minY) / h); let bar = max(24, screen.frame.maxY - screen.visibleFrame.maxY) * 1.7; s.strip.frame = CGRect(x: 0, y: screen.frame.height - bar, width: screen.frame.width, height: bar)
        }
        for (id, s) in screens where !here.contains(id) { s.village.end(); s.window.orderOut(nil); screens[id] = nil }; menuBar()
    }
    private func make(_ screen: NSScreen) -> Screen {
        let w = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false); w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow))); w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]; w.ignoresMouseEvents = true; w.canHide = false; w.isReleasedWhenClosed = false; w.isExcludedFromWindowsMenu = true; w.hasShadow = false; w.animationBehavior = .none; w.isOpaque = false; w.backgroundColor = .clear; w.alphaValue = 0; w.setFrame(screen.frame, display: false)
        let all = NSView(frame: NSRect(origin: .zero, size: screen.frame.size)); all.wantsLayer = true; all.autoresizingMask = [.width, .height]; let v = VillageView(all.bounds, folder, clock, Desktop.manner); v.autoresizingMask = [.width, .height]; v.still = still; all.addSubview(v)
        let top = NSView(frame: all.bounds); top.wantsLayer = true; top.autoresizingMask = [.width, .height]; let strip = CAGradientLayer(); strip.startPoint = CGPoint(x: 0.5, y: 1); strip.endPoint = CGPoint(x: 0.5, y: 0); strip.locations = [0, 0.5, 1]; strip.opacity = 0; top.layer!.addSublayer(strip); all.addSubview(top); w.contentView = all; let label = Label(); top.addSubview(label)
        v.pointer = { [weak self, weak w] in guard let self, let w, self.points else { return nil }; return self.mouse(over: w) }; v.pointed = { [weak v] who, at in guard let v else { return }; label.tell(who, at, v.bounds.size, v.margins) }
        // it comes out of the wallpaper when there is a picture
        v.first = { [weak w] in guard let w else { return }; NSAnimationContext.runAnimationGroup { $0.duration = trying > 0 ? 0 : 2; w.animator().alphaValue = trying > 0 ? 0.02 : 1 } }; w.orderFrontRegardless(); v.begin(); return Screen(window: w, village: v, strip: strip, label: label)
    }
    // Where the mouse is over the village, if nothing but the icons' own layer lies between them. (Whose window it is over is asked for when it has moved, and now and then)
    private var asked = (at: NSPoint(x: -1, y: -1), when: 0.0, free: false); var trialMouse: NSPoint?
    private func mouse(over w: NSWindow) -> CGPoint? {
        let p = trialMouse ?? NSEvent.mouseLocation; guard w.frame.contains(p) else { return nil }; let t = CACurrentMediaTime(); if t - asked.when > (p == asked.at ? 0.5 : 0.1) { asked = (p, t, trialMouse != nil || Desktop.free(p)) }; return asked.free ? CGPoint(x: (p.x - w.frame.minX) / w.frame.width, y: (w.frame.maxY - p.y) / w.frame.height) : nil
    }
    static func free(_ p: NSPoint) -> Bool { let n = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0); guard n > 0, let i = (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(n)) as? [[String: Any]])?.first, let layer = i["kCGWindowLayer"] as? Int else { return n <= 0 }; return layer <= Int(CGWindowLevelForKey(.desktopIconWindow)) }
    @objc private func changed() { if on { settle() } }
    @objc private func covered(_ n: Notification) { guard let w = n.object as? NSWindow, let s = screens.values.first(where: { $0.window === w }) else { return }; s.village.seen(w.occlusionState.contains(.visible)) }
    // macOS chooses black or white for the menu bar's words by the wallpaper, not by the village: where they would be hard to read there is some light, or shade, behind them
    private func menuBar() {
        guard let b = item?.button else { return }; let white = [.darkAqua, .vibrantDark].contains(b.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua, .vibrantLight, .vibrantDark]) ?? .aqua), up = clock.now().sun.up, day = Float(min(1, max(0, (up + 6) / 9))), much = white ? 0.34 * day : 0.62 * (1 - day), c = white ? CGColor(gray: 0, alpha: 1) : CGColor(gray: 1, alpha: 1)
        for s in screens.values { s.strip.colors = [c, c.copy(alpha: 0.75)!, c.copy(alpha: 0)!]; s.strip.opacity = much }
    }

    // ── The menu ──
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems(); let w = clock.wishes; func large(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
        func line(_ title: String, _ what: Selector, _ ticked: Bool = false, _ tag: Int = 0, _ to: NSMenu? = nil) { let i = NSMenuItem(title: title, action: what, keyEquivalent: ""); i.target = self; i.state = ticked ? .on : .off; i.tag = tag; (to ?? m).addItem(i) }
        func list(_ title: String, _ all: [String], _ at: Int, _ what: Selector) { let i = NSMenuItem(title: title, action: nil, keyEquivalent: ""), s = NSMenu(); s.autoenablesItems = false; for (k, n) in all.enumerated() { line(large(n), what, k == at, k, s) }; i.submenu = s; m.addItem(i) }
        let head = NSMenuItem(title: clock.now().told.replacingOccurrences(of: "   ", with: ", "), action: nil, keyEquivalent: ""); head.isEnabled = false; m.addItem(head); m.addItem(.separator())
        list("Time Goes", Wishes.paces.map { $0.0 }, w.pace, #selector(pace(_:))); list("Season", Wishes.seasons, w.season, #selector(season(_:))); list("Weather", Wishes.weathers.map { $0.0 }, w.weather, #selector(weather(_:))); list("Show Day and Hour", Wishes.clocks, w.hours, #selector(hours(_:))); m.addItem(.separator())
        line("Visit Somebody Now and Then", #selector(visits), w.visits); line("Tell What They Are Doing", #selector(tells), w.tells); if !w.visits { m.items.last!.isEnabled = false }; line("Tell Whom I Point At", #selector(point), points); line("Stand Still", #selector(stand), still); m.addItem(.separator())
        line("Open in a Window", #selector(window)); let login = SMAppService.mainApp.status == .enabled; line("Open at Login", #selector(atLogin), login); m.addItem(.separator()); line("Take It Off the Desktop", #selector(off)); line("Quit Little Hours", #selector(quit))
    }
    private func wish(jump: Bool = false, _ change: (inout Wishes) -> Void) { var w = clock.wishes; change(&w); w.keep(Desktop.kept); clock.wish(w); for s in screens.values { s.village.wish(jump: jump) }; menuBar() }
    @objc private func pace(_ i: NSMenuItem) { wish(jump: true) { $0.pace = i.tag } }
    @objc private func season(_ i: NSMenuItem) { wish(jump: true) { $0.season = i.tag } }
    @objc private func weather(_ i: NSMenuItem) { wish { $0.weather = i.tag } }
    @objc private func hours(_ i: NSMenuItem) { wish { $0.hours = i.tag } }
    @objc private func visits() { wish { $0.visits.toggle() } }
    @objc private func tells() { wish { $0.tells.toggle() } }
    @objc private func point() { points.toggle() }
    @objc private func stand() { still.toggle(); for s in screens.values { s.village.still = still } }
    @objc private func window() { open() }
    @objc private func off() { delegate.desktop(false) }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func atLogin() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register(); if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() } } }
        catch { let a = NSAlert(); a.messageText = "Little Hours could not be put among the login items."; a.informativeText = "\(error.localizedDescription)\n\nIt can be added by hand in System Settings, under General, Login Items."; NSApp.activate(ignoringOtherApps: true); a.runModal() }
    }

    // (for a trial)
    func told() -> [String] { screens.values.map { "\($0.window.frame.size) at level \($0.window.level.rawValue), \($0.window.occlusionState.contains(.visible) ? "to be seen" : "covered"), \(item?.button?.effectiveAppearance.name.rawValue ?? ""), strip \($0.strip.opacity): \($0.village.told)" } }
    func save(_ path: String) { screens.values.first?.village.save(path) }
    func trial(_ change: (inout Wishes) -> Void) { var w = clock.wishes; change(&w); clock.wish(w); for s in screens.values { s.village.wish(jump: true) } }
    // (the mouse at somebody, or at a house: a picture with the words on it)
    func trialPoint(_ house: Bool) -> String {
        guard let s = screens.values.first, let r = s.village.renderer else { return "nobody" }; let v = r.view(Float(s.window.frame.width / s.window.frame.height)), at: SIMD2<Float>; if house { at = [268, 172] } else { guard let b = r.bodies.last else { return "nobody" }; at = [b.screen.x, b.screen.y - 5] }
        let f = s.window.frame; trialMouse = NSPoint(x: f.minX + CGFloat((at.x - v.x) / v.z) * f.width, y: f.maxY - CGFloat((at.y - v.y) / v.w) * f.height); return "\(trialMouse!)"
    }
    func trialLabel(_ path: String) {
        guard let s = screens.values.first else { return }; s.village.save(path); let i = NSImage(contentsOfFile: path)!, l = s.label, k = 1280 / s.window.frame.width, r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 720, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!; NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r); i.draw(in: NSRect(x: 0, y: 0, width: 1280, height: 720)); let own = l.bitmapImageRepForCachingDisplay(in: l.bounds)!; l.cacheDisplay(in: l.bounds, to: own); let o = NSImage(size: l.bounds.size); o.addRepresentation(own); o.draw(in: NSRect(x: l.frame.minX * k, y: l.frame.minY * k, width: l.frame.width * k, height: l.frame.height * k)); NSGraphicsContext.current = nil; try? r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)); print("   the words: \"\(l.words.stringValue.replacingOccurrences(of: "\n", with: " / "))\" at \(l.frame), shown \(l.alphaValue)"); trialMouse = nil
    }
    func trialSeen(_ s: Bool) { screens.values.forEach { $0.village.seen(s) } }
    func trialStill(_ s: Bool) { screens.values.forEach { $0.village.still = s } }
    func trialMenu() -> [String] { let m = NSMenu(); menuNeedsUpdate(m); return m.items.map { "\($0.state == .on ? "✓ " : "  ")\($0.title)\($0.submenu.map { " ▸ " + $0.items.map { ($0.state == .on ? "✓" : "") + $0.title }.joined(separator: " | ") } ?? "")" } }
}

// A few words over somebody's head. They are the Mac's own, and not in the village's picture, so they are as sharp as the screen is
final class Label: NSView {
    let words = NSTextField(labelWithString: ""); private var told: Director.Pointed?, on = false
    init() { super.init(frame: .zero); wantsLayer = true; alphaValue = 0; words.maximumNumberOfLines = 0; words.alignment = .center; words.isSelectable = false; addSubview(words) }
    required init?(coder: NSCoder) { fatalError() }
    func tell(_ who: Director.Pointed?, _ at: CGPoint, _ size: CGSize, _ margins: (top: CGFloat, bottom: CGFloat)) {
        guard let who else { show(false); return }
        if told?.name != who.name || told?.text != who.text {
            func serif(_ s: CGFloat, _ w: NSFont.Weight) -> NSFont { let f = NSFont.systemFont(ofSize: s, weight: w); return f.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: s) } ?? f }
            let h = max(720, size.height), p = NSMutableParagraphStyle(); p.alignment = .center; let dark = NSShadow(); dark.shadowBlurRadius = h * 0.006; dark.shadowColor = NSColor(white: 0, alpha: 1); let s = NSMutableAttributedString(string: who.name, attributes: [.font: serif(h * 0.0145, .semibold), .foregroundColor: NSColor(red: 1, green: 0.85, blue: 0.56, alpha: 1), .paragraphStyle: p, .shadow: dark])
            if !who.text.isEmpty { s.append(NSAttributedString(string: "\n" + who.text, attributes: [.font: serif(h * 0.0125, .regular), .foregroundColor: NSColor(white: 0.98, alpha: 1), .paragraphStyle: p, .shadow: dark])) }; words.attributedStringValue = s; let box = words.sizeThatFits(NSSize(width: h * 0.36, height: h)), edge = h * 0.008; setFrameSize(NSSize(width: box.width + 2 * edge + 8, height: box.height + 2 * edge)); words.frame = bounds.insetBy(dx: edge, dy: edge); layer?.backgroundColor = CGColor(gray: 0, alpha: 0.34); layer?.cornerRadius = h * 0.008
        }
        told = who; let x = min(size.width - frame.width - 8, max(8, at.x * size.width - frame.width / 2)), y = min(size.height * (1 - margins.top) - frame.height - 8, (1 - at.y) * size.height + 6); CATransaction.begin(); CATransaction.setDisableActions(true); setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded())); CATransaction.commit(); show(true)
    }
    private func show(_ s: Bool) { if s == on { return }; on = s; NSAnimationContext.runAnimationGroup { $0.duration = s ? 0.25 : 0.5; animator().alphaValue = s ? 1 : 0 } }
}
