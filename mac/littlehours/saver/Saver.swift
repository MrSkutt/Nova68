// Little Hours as a screen saver: a view for each screen, the same village in all of them, each with a camera of its own.
//
// What a screen saver of one's own has to live with: macOS shows it in a process of its own (legacyScreenSaver), does not
// always say when it is over, and may ask for a new view without having let go of the last one. So what is large is there once
// for all views (World), it is let go when nobody shows it, and the process ends itself when the screen saver has.
import ScreenSaver

@objc(LittleHoursView) final class LittleHoursView: ScreenSaverView {
    static var kept: UserDefaults? { ScreenSaverDefaults(forModuleWithName: "se.nova68.littlehours.saver") }
    private static var clock = Clock(Wishes()), going = 0                                                       // (the same time on every screen)
    private var village: VillageView?, sheet: Sheet?; private var small: Bool { isPreview || bounds.width < 500 }                    // (isPreview alone is not always true to its name)

    override init?(frame: NSRect, isPreview: Bool) { super.init(frame: frame, isPreview: isPreview); setUp() }
    required init?(coder: NSCoder) { super.init(coder: coder); setUp() }
    private func setUp() { wantsLayer = true; layer?.backgroundColor = CGColor(gray: 0, alpha: 1); animationTimeInterval = 1; let d = DistributedNotificationCenter.default(); for n in ["com.apple.screensaver.willstop", "com.apple.screensaver.didstop"] { d.addObserver(self, selector: #selector(over(_:)), name: NSNotification.Name(n), object: nil) } }
    override var isOpaque: Bool { true }
    override func draw(_ r: NSRect) {}
    override func animateOneFrame() { village?.look() }                                                    // (the village goes at the screen's own pace; once a second this sees to it that it does)

    // ── It begins, and it ends ──
    override func startAnimation() {
        super.startAnimation(); if village != nil { return }; if LittleHoursView.going == 0 { LittleHoursView.clock = Clock(Wishes.read(LittleHoursView.kept)) }; LittleHoursView.going += 1
        let v = VillageView(bounds, Bundle(for: LittleHoursView.self).resourceURL!.appendingPathComponent("village"), LittleHoursView.clock, VillageView.Manner(words: !small)); v.autoresizingMask = [.width, .height]; v.failed = { [weak self] in self?.sorry() }; addSubview(v); village = v; v.begin()
    }
    override func stopAnimation() { super.stopAnimation(); halt() }
    private func halt() { guard let v = village else { return }; v.end(); v.removeFromSuperview(); village = nil; LittleHoursView.going -= 1 }
    // The screen saver is over: macOS does not always end what showed it, and then it would go on behind everything
    @objc private func over(_ n: Notification) { let whole = !small && village != nil; halt(); if whole && (Bundle.main.bundleIdentifier ?? "").contains("legacyScreenSaver") { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { exit(0) } } }
    private func sorry() { let l = NSTextField(labelWithString: "Little Hours could not find its village."); l.textColor = .gray; l.frame = NSRect(x: 24, y: 20, width: 400, height: 24); addSubview(l) }

    // ── Options ──
    override var hasConfigureSheet: Bool { true }
    override var configureSheet: NSWindow? { let s = Sheet(Wishes.read(LittleHoursView.kept)) { [weak self] in guard let self, self.village != nil else { return }; self.halt(); self.startAnimation() }; sheet = s; return s.window }

    // (for a trial, without a screen saver being on: how it goes, and a picture of it)
    @objc func trial() -> String { village?.told ?? "not running, the village is \(World.here == nil ? "not " : "")here" }
    @objc func picture(_ path: String) { village?.save(path) }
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
    @objc private func keep() { wishes.visits = visits.state == .on; wishes.tells = tells.state == .on; wishes.pace = lists[0].indexOfSelectedItem; wishes.season = lists[1].indexOfSelectedItem; wishes.weather = lists[2].indexOfSelectedItem; wishes.hours = lists[3].indexOfSelectedItem; wishes.keep(LittleHoursView.kept); leave(); done() }
    @objc private func leave() { if let p = window.sheetParent { p.endSheet(window) } else { NSApp.endSheet(window); window.orderOut(nil) } }
}
