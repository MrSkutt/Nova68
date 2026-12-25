// The app: a window, the desktop, or both
import AppKit

final class App: NSObject, NSApplicationDelegate {
    private var window: Window?, onDesktop: NSMenuItem?; private(set) lazy var village = Desktop(resources) { [weak self] in self?.open() }
    func applicationWillFinishLaunching(_ n: Notification) {
        let menu = NSMenu(), first = NSMenuItem(), m = NSMenu(); menu.addItem(first); first.submenu = m; let d = m.addItem(withTitle: "On the Desktop", action: #selector(turn), keyEquivalent: "d"); d.target = self; onDesktop = d; let whole = m.addItem(withTitle: "Whole Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"); whole.keyEquivalentModifierMask = [.command, .control]
        m.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"); m.addItem(.separator()); m.addItem(withTitle: "Quit Little Hours", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); NSApp.mainMenu = menu
        NSApp.setActivationPolicy(trying > 0 || Desktop.wasOn ? .accessory : .regular)
    }
    func applicationDidFinishLaunching(_ n: Notification) {
        // at login it is only on the desktop, without a window
        let e = NSAppleEventManager.shared().currentAppleEvent, login = e?.eventID == kAEOpenApplication && e?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if arguments.contains("--desktop") { print("begun by \(e == nil ? "nobody" : login ? "the login" : "somebody")"); Trial(self).run(); return }; let on = trying == 0 && Desktop.wasOn; if on { desktop(true) }; if !(on && login) { open() }
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { open(); return false }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { false }

    func closeWindow() { window?.window.close() }; var hasWindow: Bool { window != nil }                                             // (for a trial)
    func open() {
        if trying == 0 { NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps: true) }; if let window { window.window.makeKeyAndOrderFront(nil); return }; if option("at") == nil { begins.set(Date()) }
        do { window = Window(try playing()) { [weak self] in guard let self else { return }; self.window = nil; if self.village.on { NSApp.setActivationPolicy(.accessory) } else { NSApp.terminate(nil) } } } catch { let a = NSAlert(); a.messageText = "Little Hours could not find its village."; a.informativeText = error.localizedDescription; a.runModal(); NSApp.terminate(nil) }
    }
    @objc private func turn() { desktop(!village.on) }
    func desktop(_ on: Bool) { Desktop.wasOn = on; if on { village.show() } else { village.hide(); if window == nil { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { if !self.village.on && self.window == nil { NSApp.terminate(nil) } } } }; onDesktop?.state = on ? .on : .off }
}

// (a trial of the desktop, hardly to be seen: --desktop folder --try seconds)
final class Trial {
    let app: App; init(_ a: App) { app = a }
    static func memory() -> Int { var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4); _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }; return Int(i.phys_footprint / 1_000_000) }
    static func busy() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
    private func say(_ s: String) { print("\(s): \(Trial.memory()) MB, \(String(format: "%.2f", Trial.busy())) s of the processor"); app.village.told().forEach { print("   " + $0) }; fflush(stdout) }
    func run() {
        let v = app.village, to = option("desktop") ?? ".", long = Double(trying); v.show(); var at = 0.0; func then(_ s: Double, _ f: @escaping () -> Void) { at += s; DispatchQueue.main.asyncAfter(deadline: .now() + at, execute: f) }
        then(3) { self.say("three seconds") }; then(long) { self.say("\(Int(long)) more"); v.save(to + "/desk-now.png"); v.trialMenu().forEach { print("   " + $0) }; for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] where (w["kCGWindowLayer"] as! Int) < -2147483600 { print("   \(w["kCGWindowLayer"]!) \(w["kCGWindowOwnerName"]!)") } }
        then(0.1) { print("   over the desktop: " + stride(from: 200, to: 3200, by: 600).flatMap { x in stride(from: 100, to: 1800, by: 500).map { y in Desktop.free(NSPoint(x: x, y: y)) ? "yes" : "no" } }.joined(separator: " ")); print("   " + v.trialPoint(false)) }; then(1) { v.trialLabel(to + "/desk-who.png") }; then(1) { print("   " + v.trialPoint(true)) }; then(1.5) { v.trialLabel(to + "/desk-house.png") }; if arguments.contains("--point") { then(0.5) { exit(0) }; return }
        then(0.1) { v.trial { $0.season = 3; $0.hours = 2; $0.visits = true } }; then(19) { self.say("summer, and a visit"); v.save(to + "/desk-summer.png") }; then(0.1) { v.trial { $0.visits = false } }; then(7) { self.say("home again"); v.save(to + "/desk-home.png") }
        then(0.1) { v.trialStill(true) }; then(4) { self.say("still"); v.save(to + "/desk-still.png") }; then(0.1) { v.trialStill(false); v.trialSeen(false) }; then(3) { self.say("covered") }; if arguments.contains("--long") { then(92) { self.say("covered for long") } }; then(0.1) { v.trialSeen(true) }; then(4) { self.say("seen again") }; then(0.1) { self.app.open() }; then(4) { self.say("a window, too: \(self.app.hasWindow)"); self.app.closeWindow() }; then(3) { self.say("closed, a window: \(self.app.hasWindow)") }; then(0.1) { v.hide() }; then(6) { self.say("off") }; then(0.1) { exit(0) }
    }
}
