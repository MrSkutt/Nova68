// How the year goes: which of the village's scenes are seen on a day, and how much of each; and the season it is
import Foundation
import Metal

enum Season: Int { case winter, spring, summer, autumn; var name: String { ["winter", "spring", "summer", "autumn"][rawValue] } }

struct Stage: Equatable { var scene: String; var much: Float }
extension Almanac {
    private var ofYear: Int { let d = date; return [0, 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][d.month!] + min(d.day!, d.month! == 2 ? 28 : 31) }                 // (1 January is 1; 29 February is the 28th again)
    // by the same days as Nova's: 21 March, 1 June, 1 September, 1 December
    var season: Season { let n = ofYear; return n < 80 ? .winter : n < 152 ? .spring : n < 244 ? .summer : n < 335 ? .autumn : .winter }
    // The scenes: one, or two when the one is becoming the other. The snow goes in patches, the leaves come and fall little by little
    var stages: [Stage] {
        let turns: [(from: Int, to: Int, scene: String)] = [(73, 80, "spring-bare"), (110, 130, "spring"), (146, 157, "summer"), (252, 266, "autumn"), (296, 314, "autumn-bare"), (330, 338, "winter")], n = ofYear; var now = "winter"
        for t in turns { if n < t.from { break }; if n < t.to { let u = Float(n - t.from) / Float(t.to - t.from); return u <= 0 ? [Stage(scene: now, much: 1)] : [Stage(scene: now, much: 1 - u), Stage(scene: t.scene, much: u)] }; now = t.scene }; return [Stage(scene: now, much: 1)]
    }
    // How far the season a scene belongs to has gone: 0 its beginning, 1 its middle, 2 its end (as Year in seasons.cs)
    func gone(_ s: Season) -> Float {
        var n = ofYear; let first = [335, 80, 152, 244][s.rawValue], middle: Float = [55, 40, 39, 39][s.rawValue], end: Float = [109, 65, 91, 70][s.rawValue]; if s == .winter && n < 200 { n += 365 }; let t = Float(n - first); return t <= 0 ? 0 : t < middle ? t / middle : min(2, 1 + (t - middle) / (end - middle))
    }
    // A day in the middle of a season, to land on
    mutating func visit(_ s: Season, forward: Bool) { var c = DateComponents(); let d = date; (c.month, c.day) = [(12, 24), (5, 20), (6, 23), (10, 12)][s.rawValue]; c.year = d.year! + (forward ? (s == .spring && d.month == 12 ? 1 : 0) : (s == .winter || s == .autumn && d.month! <= 3 ? -1 : 0)); var g = Calendar(identifier: .gregorian); g.timeZone = TimeZone(identifier: "UTC")!; days = Int(g.date(from: c)!.timeIntervalSince1970 / 86400) }
}

// The scenes that are in the graphics card's memory: the one that is seen, and the one that it becomes. Read from the disk as they are needed
final class Scenes {
    let device: MTLDevice, folder: URL; private(set) var one: Scene, other: Scene?, much: Float = 0; private var coming: String?, came: Scene?; private let lock = NSLock()
    init(_ device: MTLDevice, _ folder: URL, _ first: [Stage]) throws { self.device = device; self.folder = folder; let s = first.sorted { $0.much > $1.much }; one = try Scene(folder.appendingPathComponent(s[0].scene + ".fine"), device); if s.count > 1 { other = try? Scene(folder.appendingPathComponent(s[1].scene + ".fine"), device); much = other == nil ? 0 : s[1].much } }
    // What is most to be seen: whose things are in front of whom, and where the water is
    var most: Scene { much > 0.5 ? other ?? one : one }
    var name: String { most.told.scene }
    func now(_ whole: [Stage], dt: Float, wait: Bool = false) {
        lock.lock(); let ready = came; came = nil; lock.unlock(); if let ready { coming = nil; if much > 0.5, let o = other { one = o }; other = ready; much = 0 }
        let wanted = whole.max { $0.much < $1.much }!, second = whole.first { $0 != wanted }; func has(_ n: String) -> Bool { one.told.scene == n || other?.told.scene == n }; for s in [wanted, second].compactMap({ $0 }) where !has(s.scene) && coming == nil { if s != wanted && !has(wanted.scene) { break }; fetch(s.scene, wait: wait); if wait { now(whole, dt: dt) }; break }
        guard let o = other else { return }; let goal: Float = whole.first { $0.scene == o.told.scene }?.much ?? 0; if !has(wanted.scene) { return }; let step = dt / 2.4; much += max(-step, min(step, goal - much)); if much >= 1 { one = o; other = nil; much = 0 } else if much <= 0 && goal == 0 { other = nil; much = 0 }
    }
    private func fetch(_ name: String, wait: Bool) { let file = folder.appendingPathComponent(name + ".fine"); coming = name; let read = { [self] in let s = try? Scene(file, device); lock.lock(); came = s; if s == nil { coming = nil }; lock.unlock() }; if wait { read() } else { DispatchQueue.global(qos: .userInitiated).async(execute: read) } }
}
