// The camera, and who is told of: as a screen saver has it, by itself, or by the mouse
import AppKit
import simd

final class Director {
    let life: Life, renderer: Renderer; var alone = true                                       // by itself: it goes to somebody now and then, and tells about them
    enum Hour: Int { case never, sometimes, always }; var tells = true, hours = Hour.sometimes; private var quarter = -1, at: Float = 0
    var visits = true { didSet { if visits == oldValue { return }; if visits { next = at + 1 } else { home() } } }
    // It is another time there: whoever it was with is somewhere else
    func home() { target = nil; go(Camera(), 6, at); until = min(until, at); next = at + 8 }
    private var from = Camera(), to = Camera(), began: Float = -100, takes: Float = 1, next: Float = 9, told: (name: String, text: String)?, shown: (name: String, text: String)?, much: Float = 0, until: Float = 0, after: Float = 0, target: Person?, last: [String] = []; private var clock: Float = 6, clockText = ""
    let caption: Words, hour: Words
    init(_ life: Life, _ renderer: Renderer) {
        self.life = life; self.renderer = renderer; let holder = Holder()
        func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont { let f = NSFont.systemFont(ofSize: size, weight: weight); return f.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? f }
        caption = Words(at: [0.5, 0.945], anchor: [0.5, 1]) { h in guard let t = holder.told else { return nil }; let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineSpacing = h * 0.004; let s = NSMutableAttributedString(string: t.name, attributes: [.font: serif(h * 0.036, .semibold), .foregroundColor: NSColor(red: 1, green: 0.85, blue: 0.56, alpha: 1), .paragraphStyle: p]); if !t.text.isEmpty { s.append(NSAttributedString(string: "\n" + t.text, attributes: [.font: serif(h * 0.030, .regular), .foregroundColor: NSColor(white: 0.98, alpha: 1), .paragraphStyle: p])) }; return s }
        hour = Words(at: [0.5, 0.012], anchor: [0.5, 0]) { h in NSAttributedString(string: holder.hour, attributes: [.font: serif(h * 0.027, .medium), .foregroundColor: NSColor(white: 0.98, alpha: 0.95), .kern: h * 0.0008]) }; self.holder = holder; renderer.words = [caption, hour]
    }
    final class Holder { var told: (name: String, text: String)?; var hour = "" }; private let holder: Holder
    func tellTime(_ seconds: Float) { clock = max(clock, seconds) }

    private func say(_ p: Person) -> (String, String) { if p.key == "dog" { return (p.name, p.about) }; return (p.name, p.line?.text ?? p.about) }
    // Somebody one can see: not behind a house, not at the edge
    private func seen() -> [(person: Person, screen: (x: Float, y: Float, far: Float), high: Float)] { renderer.bodies.filter { b in b.screen.x > 20 && b.screen.x < 620 && b.screen.y > 60 && b.screen.y < 352 && renderer.scene.far(b.screen.x, b.screen.y - b.high * 0.7 * 640 / b.screen.far) > b.screen.far - 6 } }
    private func go(_ c: Camera, _ seconds: Float, _ t: Float) { from = renderer.camera; to = c; began = t; takes = seconds }
    func look(at key: String) { if let p = life.people.first(where: { $0.key == key }), p.here { target = p; let e = Eye.see(p.at); renderer.camera = Camera(x: e.x, y: e.y - 14, wide: 230, focus: e.far, unsharp: 1); from = renderer.camera; to = from; tell(say(p), 0, 1e6, 0); much = 1; next = 1e9 } }
    // For a film: to somebody, or home again
    func visit(_ key: String, _ t: Float, seconds: Float, wide: Float? = nil) { guard let p = life.people.first(where: { $0.key == key }), p.here else { print("\(key) is not outdoors"); return }; let e = Eye.see(p.at); target = p; go(Camera(x: e.x, y: e.y - 14, wide: wide ?? max(200, 240 * 900 / e.far), focus: e.far, unsharp: 1), 5.5, t); tell(say(p), 3.6, seconds - 4.5, t); next = 1e9 }
    func home(_ t: Float, _ seconds: Float = 6) { target = nil; go(Camera(), seconds, t); until = min(until, t); next = 1e9 }
    private func tell(_ what: (String, String), _ wait: Float, _ long: Float, _ t: Float) { told = what; after = t + wait; until = t + wait + long }

    func step(_ t: Float, _ dt: Float, pointer: SIMD2<Float>?) {
        at = t; if alone {
            if !visits && target == nil { next = t + 1e6 }
            if t > next {
                // a while with somebody, a while with all of it; not the same as lately
                let all = seen(), new = all.filter { !last.contains($0.person.key) && $0.person.key != "station" || all.count < 3 }; if target == nil, let b = (new.isEmpty ? all : new).randomElement() { target = b.person; last.append(b.person.key); if last.count > 5 { last.removeFirst() }; go(Camera(x: b.screen.x, y: b.screen.y - 14, wide: min(400, max(215, 250 * 900 / b.screen.far)), focus: b.screen.far, unsharp: 1), 7, t); tell(say(b.person), 4.5, 9, t); next = t + 17 }
                else if target == nil, let h = life.houses.filter({ !$0.value.about.isEmpty && !last.contains($0.key) }).randomElement(), let p = house(h.key) { last.append(h.key); if last.count > 5 { last.removeFirst() }; go(Camera(x: p.x, y: p.y - 20, wide: 330, focus: p.far, unsharp: 0.9), 7, t); tell((h.value.name, h.value.about), 4.5, 8, t); next = t + 16 }
                else { target = nil; go(Camera(), 8, t); next = t + 14 + Float.random(in: 0...8) }
            }
            if let p = target { if p.here { let e = Eye.see(p.at); to.x += (e.x - to.x) * min(1, dt * 0.8); to.y += (e.y - 14 - to.y) * min(1, dt * 0.8); to.focus = e.far; if let told, told.0 == p.name { let s = say(p); if s.1 != told.1 && t < until - 3 { self.told = s } } } else if next > t + 1 { next = t + 1; until = min(until, t) } }
            var u = min(1, max(0, (t - began) / takes)); u = u * u * u * (u * (u * 6 - 15) + 10); func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * u }; let slow = Camera(x: mix(from.x, to.x) + 5 * sin(t * 0.06), y: mix(from.y, to.y) + 3 * sin(t * 0.047), wide: exp(mix(log(from.wide), log(to.wide))) * (1 - 0.018 * (0.5 - 0.5 * cos(t * 0.05))), focus: mix(from.focus, to.focus), unsharp: mix(from.unsharp, to.unsharp)); renderer.camera = slow
        } else {
            target = nil; let c = renderer.camera; if c.wide < 639 || abs(c.x - 320) > 0.5 || c.unsharp > 0.31 { let k = min(1, dt * 2.5); renderer.camera = Camera(x: c.x + (320 - c.x) * k, y: c.y + (180 - c.y) * k, wide: c.wide + (640 - c.wide) * k, focus: c.focus + (890 - c.focus) * k, unsharp: c.unsharp + (0.3 - c.unsharp) * k) }
            if let q = pointer { if let w = who(q) { let what = (w.name, w.text); if told == nil || told! != what { tell(what, 0, 1.2, t) } else { until = t + 1.2 } } }
        }
        let on = told != nil && t >= after && t < until && (shown == nil || shown! == told!); if on, shown == nil { shown = told; holder.told = shown; caption.again() }; much += ((on ? 1 : 0) - much) * min(1, dt * (alone ? 1.6 : 7)); if on && much > 0.995 { much = 1 }; if !on && much < 0.02 { much = 0; shown = nil; if t >= until { told = nil } }; caption.much = tells ? much : 0; if hours == .always { clock = 1 } else if hours == .never { clock = 0 } else if alone { let q = renderer.now.minute / 15; if q != quarter { if quarter >= 0 { clock = max(clock, 9) }; quarter = q } }                    // (every quarter of an hour, for a while)
        clock -= dt; let text = renderer.now.told; if text != clockText { clockText = text; holder.hour = text; hour.again() }; hour.much += ((clock > 0 ? 0.92 : 0) - hour.much) * min(1, dt * 3)
    }
    // Somebody, the train or a house, at a spot in the village's own pixels; the words about it have their place over their head, or over the pointer
    struct Pointed: Equatable { let name: String, text: String, house: Bool; var x: Float, y: Float }
    private func who(_ q: SIMD2<Float>) -> Pointed? {
        for b in renderer.bodies.reversed() { let s = 640 / b.screen.far; if abs(q.x - b.screen.x) < 7 * s + 2 && q.y < b.screen.y + 3 && q.y > b.screen.y - b.high * s - 3 { let w = say(b.person); return Pointed(name: w.0, text: w.1, house: false, x: b.screen.x, y: b.screen.y - b.high * s - 2) } }
        if let train = life.train, let e = life.cars.lazy.map({ Eye.see($0.at) }).first(where: { abs(q.x - $0.x) < 22 && q.y < $0.y + 2 && q.y > $0.y - 20 }) { return Pointed(name: "The train", text: train.text, house: false, x: q.x, y: e.y - 24) }
        let n = renderer.scene.name(q.x, q.y); if !n.isEmpty, let h = life.houses[n] { return Pointed(name: h.name, text: h.about, house: true, x: q.x, y: q.y - 5) }; return nil
    }
    // On the desktop, where the mouse is on its way to other things: it has to stay a moment, at a house a little longer. The words stay where they came
    private var over: Pointed?, since: Float = 0
    func pointed(_ q: SIMD2<Float>?) -> Pointed? {
        guard let q, var w = who(q) else { over = nil; return nil }; if over?.name != w.name { over = w; since = at } else if w.house { w.x = over!.x; w.y = over!.y }; if w.house && at - since < 0.5 { over = w }; return at - since > (w.house ? 0.5 : 0.15) ? w : nil
    }
    private func house(_ key: String) -> (x: Float, y: Float, far: Float)? { let name = key.replacingOccurrences(of: "the ", with: ""); guard let p = renderer.scene.told.shines.first(where: { renderer.scene.told.lights[$0.light] == name }) else { return nil }; return Eye.see(F3(p.at[0], p.at[1], p.at[2])) }
    func wake(_ t: Float) { alone = false; if until > t + 1 { until = t } }
    func rest(_ t: Float) { if !alone { alone = true; from = renderer.camera; to = Camera(); began = t; takes = 6; next = t + 9 } }
}
