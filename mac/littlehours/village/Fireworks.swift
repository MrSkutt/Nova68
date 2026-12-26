// The turn of the year: fireworks from a quarter to twelve on New Year's Eve till a quarter to one, as in
// HD/examples/asm/littlehours/littlehours.s (`fireworks`): now and then a rocket before twelve, three at twelve and then
// many, fewer after a while. Each goes up from beyond the village, leaves embers behind it and bursts into a ball or a
// ring of sparks, of one colour or two (the Christmas tree's five); the bursts light the village a little.
import simd

final class Fireworks {
    private struct Spark { var at: F3; var v: F3; var life: Float; var colour: Int; var kind: Kind; var high: Float = 0 }
    private enum Kind { case spark, rocket, ember }
    private var sparks: [Spark] = [], wait: Float = 0, greeted = false, trail: Float = 0
    private(set) var glow = F3()                                                     // the bursts' light on the village, for the sky's
    private(set) var bangs = 0                                                       // how many have burst, for the sounds
    private static let colours: [F3] = [F3(1.0, 0.30, 0.24), F3(1.0, 0.72, 0.26), F3(0.36, 0.95, 0.42), F3(0.40, 0.62, 1.0), F3(1.0, 0.50, 0.74)]
    // up to which second from twelve: seconds till the next one at least, and more by chance
    private static let paces: [(Double, Float, Float)] = [(-120, 10, 15), (0, 2.5, 5), (600, 0.4, 1.1), (1500, 1.7, 4.7), (.infinity, 8.3, 21.7)]

    // turn: seconds from the turn of the year, or nil on other days
    func step(_ turn: Double?, dt: Float) {
        glow *= max(0, 1 - dt * 2.5)
        if let t = turn, t >= -900, t < 2700 {
            if t < 0 { greeted = false } else if !greeted { greeted = true; for _ in 0..<3 { launch() }; wait = 0.7 }
            wait -= dt; if wait <= 0, let p = Fireworks.paces.first(where: { t < $0.0 }) { wait = p.1 + Float.random(in: 0...p.2); launch() }
        } else if sparks.isEmpty { return }
        var born: [Spark] = []; trail += dt; let embers = trail > 0.05; if embers { trail = 0 }
        for i in sparks.indices {
            var s = sparks[i]; s.life -= dt
            switch s.kind {
            case .rocket:
                s.v.z -= 250 * dt; s.at += s.v * dt; if embers { born.append(Spark(at: s.at - F3(0, 0, 3), v: F3(), life: 0.24, colour: 1, kind: .ember)) }
                if s.at.z >= s.high || s.v.z < 40 { s.life = 0; born += burst(s) }
            default:
                s.v *= max(0, 1 - 1.1 * dt); s.v.z -= 45 * dt; s.at += s.v * dt
            }
            sparks[i] = s
        }
        sparks.removeAll { $0.life <= 0 }; sparks += born
    }

    private func launch() { sparks.append(Spark(at: F3(Float.random(in: -520...520), Float.random(in: 380...470), 60), v: F3(Float.random(in: -12...12), 0, Float.random(in: 430...470)), life: 9, colour: Int.random(in: 0..<5), kind: .rocket, high: Float.random(in: 300...350))) }      // (it bursts over the forest)

    // A ball (each as fast as it happens to be, every way) or a ring (all alike, round as one sees it)
    private func burst(_ r: Spark) -> [Spark] {
        let ring = Bool.random(), two = Int.random(in: 0..<4) == 0; var out: [Spark] = []
        for k in 0..<30 {
            let colour = two && k % 2 == 1 ? (r.colour + 2) % 5 : r.colour, way: F3
            if ring { let a = Float(k) / 30 * 2 * .pi + Float.random(in: 0...0.1); way = F3(cos(a), 0, sin(a)) * Float.random(in: 150...160) }
            else { let z = Float.random(in: -1...1), a = Float.random(in: 0...(2 * .pi)), w = sqrt(1 - z * z); way = F3(w * cos(a), w * sin(a), z) * Float.random(in: 95...170) }
            out.append(Spark(at: r.at, v: way, life: Float.random(in: 1.5...2.0), colour: colour, kind: .spark))
        }
        glow += Fireworks.colours[r.colour] * 0.035; bangs += 1; return out
    }

    // What is drawn: glowing dots, as the tree's lights are (large while young, fading and twinkling at the end)
    func puffs(_ time: Float) -> [PuffOut] {
        sparks.enumerated().map { k, s in
            switch s.kind {
            case .rocket: return PuffOut(at: F4(s.at, 4.5), look: F4(0.55, 0, 1, 1))
            case .ember: return PuffOut(at: F4(s.at, 3.2), look: F4(s.life / 0.24 * 0.5, 0, 1, 1))
            case .spark: let twinkle: Float = s.life < 0.47 && (Int(time * 30) + k) % 4 == 0 ? 0.2 : 1; return PuffOut(at: F4(s.at, 4.5 + 4 * min(1, (s.life - 1) * 1.2)), look: F4(min(1, s.life / 0.55) * twinkle, 0, Float(s.colour), 1))
            }
        }
    }
}
