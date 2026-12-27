// Who lives in the village, and where they are: read from the same texts as Nova 68's Little Hours (village.txt and the
// season's own), and worked out from the time alone
import Foundation
import simd

struct Line { var minute: Int; var place: Int; var how: String; var text: String; var carry = "" }     // (carry: candles, star or lantern, said after how)
final class Person {
    let key: String; let who: Int; var name = "", about = "", follows: String?, lines: [Line] = []
    var here = false, inside: Int?, at = F3(), way: Float = -.pi / 2, turned: Float = -.pi / 2, stride: Float = 0, walks: Float = 0, works: Float = 0, skates = false, swims = false, time = 0.0, line: Line?
    init(_ key: String, _ who: Int) { self.key = key; self.who = who }
}
struct Car { var at: F3; var east: Bool; var engine: Bool }

final class Life {
    let scenes: Scenes; var scene: Scene { scenes.most }; private let texts: URL; private(set) var season: Season?; private(set) var people: [Person] = []; private(set) var houses: [String: (name: String, about: String)] = [:]; private(set) var trains: [Line] = []; private(set) var cars: [Car] = []; private(set) var train: Line?; var latitude = 59.0
    private var place: [String: Int] = [:]; private var next: [[Int]] = [], long: [[Float]] = []; var lit: [Float]; var fire: [Bool]
    static let everybody = ["baker", "clockmaker", "postwoman", "watchman", "girl", "boy", "teacher", "farmer", "old", "writer", "station", "vicar", "dog", "cat", "fox", "cow", "calf", "duck"]
    private static let beside: [SIMD2<Float>] = [[0, 0], [9, 3], [-10, 2], [6, -8], [14, -4], [-14, -5], [-8, 8], [10, 9], [2, -12], [-16, 3], [17, 4], [-4, 13], [6, -7], [12, -11], [0, 0], [-22, -6], [26, 8], [0, 0]]

    init(_ scenes: Scenes, texts: URL) {
        self.scenes = scenes; self.texts = texts; let scene = scenes.one; lit = Array(repeating: 0, count: scene.told.lights.count); fire = Array(repeating: false, count: scene.told.lights.count); people = Life.everybody.enumerated().map { Person($1, $0) }
        let places = scene.told.places, n = places.count; for (k, p) in places.enumerated() { place[p.name] = k }; long = Array(repeating: Array(repeating: 1e9, count: n), count: n); next = (0..<n).map { _ in Array(0..<n) }; for k in 0..<n { long[k][k] = 0 }
        for w in scene.told.ways { let a = place[w[0]]!, b = place[w[1]]!, d = simd_distance(SIMD2(places[a].at[0], places[a].at[1]), SIMD2(places[b].at[0], places[b].at[1])); long[a][b] = d; long[b][a] = d }
        for k in 0..<n { for i in 0..<n { for j in 0..<n where long[i][k] + long[k][j] < long[i][j] { long[i][j] = long[i][k] + long[k][j]; next[i][j] = next[i][k] } } }
    }
    // Another season: what they do then, and what they are called
    // (and another day, when the texts have days of their own: [girl on 12-13], [baker on midsummer], [vicar on 2027-07-10])
    private var readFor = -1, hasDays = false
    func turn(_ s: Season, _ now: Almanac) {
        guard s != season || (hasDays && now.days != readFor) else { return }; season = s; readFor = now.days; hasDays = false
        for p in people { p.lines = []; p.name = ""; p.about = ""; p.follows = nil; p.here = false }; houses = [:]; trains = []; for file in ["village", s.name] { read((try? String(contentsOf: texts.appendingPathComponent(file + ".txt"), encoding: .utf8)) ?? "", now.date) }
    }
    // Whether a day of its own ("06-20", "2027-07-10", "midsummer": the Friday from the 19th to the 25th of June) is today
    private static func isToday(_ spec: String, _ d: DateComponents) -> Bool {
        if spec == "midsummer" { return d.month == 6 && (19...25).contains(d.day ?? 0) && d.weekday == 6 }
        let n = spec.split(separator: "-").map { Int($0) ?? -1 }
        if n.count == 2 { return n[0] == d.month && n[1] == d.day }
        if n.count == 3 { return n[0] == d.year && n[1] == d.month && n[2] == d.day }
        return false
    }
    private func read(_ text: String, _ date: DateComponents) {
        var about = "", person: Person?, skip = false; for raw in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let l = raw.trimmingCharacters(in: .whitespaces); if l.isEmpty || l.hasPrefix("#") { continue }
            if l.hasPrefix("[") {
                about = String(l.dropFirst().prefix { $0 != "]" }); skip = false
                if let on = about.range(of: " on ") { hasDays = true; let spec = String(about[on.upperBound...]); about = String(about[..<on.lowerBound]); skip = !Life.isToday(spec, date) }
                person = skip ? nil : people.first { $0.key == about }; person?.lines = []; continue
            }
            if skip { continue }
            if l.first!.isNumber { let parts = l.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }, words = parts[0].split(separator: " ").map(String.init), t = words[0].split(separator: ".").map { Int($0) ?? 0 }; guard parts.count == 2, words.count > 1, t.count == 2 else { continue }; let line = Line(minute: t[0] * 60 + t[1], place: place[words[1]] ?? 0, how: words.count > 2 ? words[2] : words[1], text: parts[1], carry: words.count > 3 ? words[3] : ""); if about == "train" { trains.append(line) } else { person?.lines.append(line) }; continue }
            let parts = l.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }; guard parts.count == 2 else { continue }
            switch parts[0] { case "latitude": latitude = Double(parts[1]) ?? 59; case "follows": person?.follows = parts[1]; case "name": if let person { person.name = parts[1] } else { houses[about, default: ("", "")].name = parts[1] }; case "is": if let person { person.about = parts[1] } else { houses[about, default: ("", "")].about = parts[1] }; default: break }
        }
    }

    // ── Where everybody is ──
    func live(_ now: Almanac, dt: Float, jumped: Bool) {
        turn(now.season, now)
        for p in people where p.follows == nil { where_(p, now) }; for p in people { if let f = p.follows, let leader = people.first(where: { $0.key == f }) { follow(p, leader) } }
        for p in people { var d = p.way - p.turned; d -= 2 * .pi * (d / (2 * .pi)).rounded(); p.turned = jumped ? p.way : p.turned + d * min(1, dt * 7) }
        cars = []; train = nil; for t in trains { let s = now.seconds - Double(t.minute) * 60; if s >= 0 && s < 110 { train = t; run(s, east: t.how != "west") } }
    }
    private func at(_ k: Int) -> SIMD2<Float> { let p = scene.told.places[k].at; return [p[0], p[1]] }
    private func stand(_ p: Person, _ q: SIMD2<Float>, ice: Bool = false) {
        p.here = true; p.at = F3(q.x, q.y, ice ? -5.7 : scene.ground(q.x, q.y)); if season == .winter { return }; let u = q - SIMD2(-40, 14), t = -0.8 * u.x - 0.6 * u.y, side = 0.6 * u.x - 0.8 * u.y; if t > -5 && t < 41 && abs(side) < 6.6 { p.at.z = max(p.at.z, 3.3); return }                                                // (on the jetty)
        let pond = sqrt(pow((q.x + 165) / 158, 2) + pow((q.y + 48) / (72 + 14 * sin(q.x * 0.02)), 2)); if pond < 1.0 && p.key != "duck" { let deep = min(1, (1.0 - pond) / 0.14); p.at.z = -6 - (p.key == "dog" ? 4.6 : 8.6 * (Look.winter[p.key]?.tall ?? 1)) * deep; if deep > 0.9 { p.swims = true } }                                 // (into the pond, a step at a time)
    }
    private func where_(_ p: Person, _ now: Almanac) {
        p.here = false; p.inside = nil; p.walks = 0; p.works = 0; p.skates = false; p.swims = false; p.line = nil; guard !p.lines.isEmpty else { return }; let k = p.lines.lastIndex { $0.minute <= now.minute } ?? p.lines.count - 1, line = p.lines[k], before = p.lines[(k + p.lines.count - 1) % p.lines.count]; p.line = line
        var t = now.seconds - Double(line.minute) * 60; if t < 0 { t += 86400 }; p.time = t; var a = before.place; let b = line.place; let all = Double(long[a][b]) / 17
        if a != b && t < all {
            var left = Float(t) * 17; while true { let n = next[a][b], l = long[a][n]; if left < l || n == b { let u = at(a), v = at(n), d = simd_normalize(v - u); stand(p, u + d * min(left, l), ice: false); p.way = atan2(d.y, d.x); p.stride = Float(t) * 17 * 0.42 * .pi / 2; p.walks = 1; return }; left -= l; a = n }
        }
        if a != b { t -= all }; switch line.how { case "in": p.inside = b; return; case "sleep", "gone": return; default: break }
        let c = at(b) + Life.beside[p.who], own = Float(p.who) * 1.7, s = Float(t)
        switch line.how {
        case "strolls", "plays":
            let plays = line.how == "plays", r: Float = plays ? 26 : 30, u = s * (plays ? 0.21 : 0.05) + own, v = u * 0.7 + 1.1; stand(p, c + [sin(u) * r, cos(v) * r * 0.6]); p.way = atan2(-sin(v) * r * 0.42, cos(u) * r); p.stride = v * r * 0.62 * .pi / 2 * 1.4; p.walks = 1
        case "swims":
            let u = s * 0.045 + own, v = 2 * u, duck = p.key == "duck"; stand(p, [-186 + 72 * sin(u), -48 + 26 * sin(v)], ice: true); p.at.z = duck ? -6.4 : -6 - 8.6 * (Look.winter[p.key]?.tall ?? 1); p.way = atan2(cos(v) * 52, cos(u) * 72); p.stride = s * (duck ? 5 : 1.7) + own; p.walks = duck ? 0.6 : 0.5; p.swims = true
        case "skates":
            let u = s * 0.17 + own, v = 2 * u; stand(p, [-178 + 96 * sin(u), -48 + 26 * sin(v)], ice: true); p.way = atan2(cos(v) * 52, cos(u) * 96); p.stride = v * 1.6; p.walks = 0.8; p.skates = true
        default:
            stand(p, c); let look = sin(s * 0.11 + own) + 0.6 * sin(s * 0.047 + own * 2); p.way = -.pi / 2 + (look > 0.9 ? 0.8 : look < -0.9 ? -0.9 : look * 0.25); if line.how == "works" { p.works = 1; p.stride = s * 3.2 + own }
        }
    }
    private func follow(_ p: Person, _ q: Person) { p.here = q.here; p.swims = false; p.inside = nil; p.line = q.line; guard q.here else { return }; let f = SIMD2(cos(q.turned), sin(q.turned)), side = SIMD2(-f.y, f.x); stand(p, SIMD2(q.at.x, q.at.y) - f * 13 + side * 6); p.way = q.way; p.walks = q.walks; p.stride = q.stride * 1.5; p.works = 0; if p.at.z < -9 { p.swims = true } }
    private func run(_ s: Double, east: Bool) {
        // it comes, stands 45 seconds, and goes: 85 units a second at most
        var x: Double; if s < 7 { x = s * 85 - 1197.5 } else if s < 21.1667 { let t = s - 21.1667; x = -3 * t * t } else if s < 66.1667 { x = 0 } else if s < 80.3333 { let t = s - 66.1667; x = 3 * t * t } else { x = (s - 80.3333) * 85 + 602.1 }
        if !east { x = -x }; x -= 160; for k in 0..<5 { cars.append(Car(at: F3(Float(x), 660, 152.5), east: east, engine: k == 0)); x += east ? -63 : 63 }
    }

    // In the summer only the bakery and the sauna have a fire
    func smokes(_ light: Int) -> Bool { fire[light] && (season != .summer || ["bakery", "sauna"].contains(scene.told.lights[light])) }

    // ── The lights ── who is at home and awake; the street's when it gets dark, one after the other; the tree's till Knut's day
    func lights(_ now: Almanac, dt: Float, jumped: Bool) {
        let up = now.sun.up, date = now.date; fire = fire.map { _ in false }; for p in people { if let i = p.inside, let l = scene.told.lights.firstIndex(of: scene.told.places[i].name) { fire[l] = true } }
        var goal = Array(repeating: Float(0), count: lit.count); if up < 4.5 { for k in goal.indices where fire[k] { goal[k] = 1 } }; for (k, p) in scene.told.posts.enumerated() where up < 1.6 - 0.13 * Double(k) { goal[p.light] = 1 }
        if let tree = scene.told.lights.firstIndex(of: "tree"), up < 2.5, now.minute >= 390 && now.minute < 1415, now.season == .winter ? date.month == 12 || date.month == 1 && date.day! <= 13 : now.season == .autumn && date.month! >= 10 { goal[tree] = 1 }
        for k in goal.indices { lit[k] = jumped ? goal[k] : lit[k] + (goal[k] - lit[k]) * min(1, dt * 1.6) }
    }
}
