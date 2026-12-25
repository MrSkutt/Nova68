// The village as the desktop: a window for each screen, above the wallpaper and below the icons, that the mouse goes through.
// The wallpaper is as it was: when the village is not on the desktop, there it is. A small house in the menu bar has what can
// be chosen.
//
// It is there all day, so it is to cost little: thirty pictures a second, none when windows cover all of it, fewer and smaller
// on the battery, and one now and then when the Mac is to save, or when that is wished for.
import AppKit
import ServiceManagement

final class Desktop: NSObject, NSMenuDelegate {
    private struct Screen { let window: NSWindow, village: VillageView, strip: CAGradientLayer }
    static var kept: UserDefaults { UserDefaults.standard }; static var wasOn: Bool { get { kept.bool(forKey: "desktop") } set { kept.set(newValue, forKey: "desktop") } }
    private var screens: [CGDirectDisplayID: Screen] = [:], item: NSStatusItem?, timer: Timer?, clock = Clock(Desktop.read()); private let folder: URL, open: () -> Void; private(set) var on = false
    static let manner = VillageView.Manner(widest: 3200, worked: 3200, saving: 1920, fast: 30, slow: 20, words: true, fades: false, rests: true, lights: 7)
    private var still: Bool { get { Desktop.kept.bool(forKey: "still") } set { Desktop.kept.set(newValue, forKey: "still") } }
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
        let top = NSView(frame: all.bounds); top.wantsLayer = true; top.autoresizingMask = [.width, .height]; let strip = CAGradientLayer(); strip.startPoint = CGPoint(x: 0.5, y: 1); strip.endPoint = CGPoint(x: 0.5, y: 0); strip.locations = [0, 0.5, 1]; strip.opacity = 0; top.layer!.addSublayer(strip); all.addSubview(top); w.contentView = all
        // it comes out of the wallpaper when there is a picture
        v.first = { [weak w] in guard let w else { return }; NSAnimationContext.runAnimationGroup { $0.duration = trying > 0 ? 0 : 2; w.animator().alphaValue = trying > 0 ? 0.02 : 1 } }; w.orderFrontRegardless(); v.begin(); return Screen(window: w, village: v, strip: strip)
    }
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
        line("Visit Somebody Now and Then", #selector(visits), w.visits); line("Tell What They Are Doing", #selector(tells), w.tells); if !w.visits { m.items.last!.isEnabled = false }; line("Stand Still", #selector(stand), still); m.addItem(.separator())
        line("Open in a Window", #selector(window)); let login = SMAppService.mainApp.status == .enabled; line("Open at Login", #selector(atLogin), login); m.addItem(.separator()); line("Take It Off the Desktop", #selector(off)); line("Quit Little Hours", #selector(quit))
    }
    private func wish(jump: Bool = false, _ change: (inout Wishes) -> Void) { var w = clock.wishes; change(&w); w.keep(Desktop.kept); clock.wish(w); for s in screens.values { s.village.wish(jump: jump) }; menuBar() }
    @objc private func pace(_ i: NSMenuItem) { wish(jump: true) { $0.pace = i.tag } }
    @objc private func season(_ i: NSMenuItem) { wish(jump: true) { $0.season = i.tag } }
    @objc private func weather(_ i: NSMenuItem) { wish { $0.weather = i.tag } }
    @objc private func hours(_ i: NSMenuItem) { wish { $0.hours = i.tag } }
    @objc private func visits() { wish { $0.visits.toggle() } }
    @objc private func tells() { wish { $0.tells.toggle() } }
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
    func trialSeen(_ s: Bool) { screens.values.forEach { $0.village.seen(s) } }
    func trialStill(_ s: Bool) { screens.values.forEach { $0.village.still = s } }
    func trialMenu() -> [String] { let m = NSMenu(); menuNeedsUpdate(m); return m.items.map { "\($0.state == .on ? "✓ " : "  ")\($0.title)\($0.submenu.map { " ▸ " + $0.items.map { ($0.state == .on ? "✓" : "") + $0.title }.joined(separator: " | ") } ?? "")" } }
}
