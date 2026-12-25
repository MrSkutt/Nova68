// What everybody looks like: a few round shapes each, that the graphics card sees by rays in every frame. The same measures
// and colours as tools/assets/examples/asm/littlehours/people.cs
import Foundation
import simd

struct Shape { var a: F4; var b: F4; var c: F4 }                                                            // a: where, kind; b: how large; c: colour, shines
enum Kind: Float { case capsule, egg, cone, box, cylinder, cut, ring, hair, shawl, wheel, boiler }

struct Look {
    var tall: Float, coat: F3, legs: F3, hat: String, hatColour: F3, scarf: F3, hair: F3, has = "", skirt = false, beard = false, kind = "", spots = F3(), arms: F3? = nil, hands: F3? = nil, young = 0, grown: Float = 1
    static func c(_ r: Float, _ g: Float, _ b: Float) -> F3 { F3(r, g, b) }
    static let skin = c(0.90, 0.68, 0.56), black = c(0.14, 0.13, 0.15), white = c(0.93, 0.93, 0.92), brown = c(0.36, 0.24, 0.17), grey = c(0.60, 0.60, 0.62), red = c(0.72, 0.16, 0.14), blue = c(0.20, 0.32, 0.56), green = c(0.20, 0.40, 0.27), yellow = c(0.90, 0.70, 0.22)
    static let winter: [String: Look] = [
        "baker": Look(tall: 1.02, coat: white, legs: grey, hat: "cap", hatColour: white, scarf: red, hair: brown, has: "basket"),
        "clockmaker": Look(tall: 1.0, coat: c(0.30, 0.26, 0.38), legs: black, hat: "tall", hatColour: black, scarf: grey, hair: grey, beard: true),
        "postwoman": Look(tall: 1.0, coat: blue, legs: black, hat: "peak", hatColour: blue, scarf: yellow, hair: c(0.70, 0.36, 0.18), has: "bag"),
        "watchman": Look(tall: 1.08, coat: c(0.34, 0.33, 0.28), legs: black, hat: "wide", hatColour: black, scarf: red, hair: grey, has: "lantern", beard: true),
        "girl": Look(tall: 0.68, coat: red, legs: blue, hat: "knit", hatColour: white, scarf: white, hair: c(0.86, 0.68, 0.36)),
        "boy": Look(tall: 0.72, coat: green, legs: brown, hat: "knit", hatColour: yellow, scarf: red, hair: brown),
        "teacher": Look(tall: 1.0, coat: c(0.46, 0.20, 0.32), legs: c(0.26, 0.18, 0.24), hat: "shawl", hatColour: c(0.76, 0.68, 0.56), scarf: c(0.66, 0.34, 0.42), hair: brown, skirt: true),
        "farmer": Look(tall: 1.06, coat: brown, legs: black, hat: "fur", hatColour: c(0.44, 0.36, 0.28), scarf: green, hair: brown, has: "broom", beard: true),
        "old": Look(tall: 0.92, coat: c(0.36, 0.40, 0.44), legs: c(0.30, 0.30, 0.34), hat: "shawl", hatColour: red, scarf: grey, hair: white, has: "basket", skirt: true),
        "writer": Look(tall: 1.04, coat: black, legs: black, hat: "none", hatColour: black, scarf: c(0.76, 0.52, 0.20), hair: c(0.30, 0.22, 0.16)),
        "station": Look(tall: 1.02, coat: c(0.15, 0.18, 0.28), legs: c(0.15, 0.18, 0.28), hat: "peak", hatColour: red, scarf: white, hair: grey, has: "broom", beard: true),
        "vicar": Look(tall: 1.04, coat: black, legs: black, hat: "none", hatColour: black, scarf: white, hair: white, skirt: true),
        "dog": Look(tall: 0.92, coat: c(0.62, 0.42, 0.24), legs: brown, hat: "none", hatColour: brown, scarf: red, hair: brown, kind: "dog"), "cat": Look(tall: 0.62, coat: c(0.24, 0.23, 0.25), legs: black, hat: "none", hatColour: white, scarf: white, hair: black, kind: "cat"), "fox": Look(tall: 0.86, coat: c(0.80, 0.38, 0.14), legs: black, hat: "none", hatColour: white, scarf: white, hair: white, kind: "fox"),
        "cow": Look(tall: 1, coat: c(0.90, 0.88, 0.84), legs: black, hat: "none", hatColour: black, scarf: red, hair: black, kind: "cow", spots: c(0.44, 0.26, 0.17)), "calf": Look(tall: 0.62, coat: c(0.56, 0.34, 0.22), legs: black, hat: "none", hatColour: black, scarf: yellow, hair: black, kind: "cow", spots: c(0.90, 0.88, 0.84)), "duck": Look(tall: 0.8, coat: c(0.62, 0.52, 0.40), legs: black, hat: "none", hatColour: c(0.16, 0.42, 0.28), scarf: white, hair: black, kind: "duck"),
    ]
    // What they have on in the rest of the year: as people.cs has it
    static let straw = c(0.92, 0.82, 0.54), linen = c(0.92, 0.90, 0.84); private static var made: [Season: [String: Look]] = [:]
    static func dressed(_ s: Season) -> [String: Look] {
        if s == .winter { return winter }; if let m = made[s] { return m }; var all = winter.mapValues { l -> Look in var l = l; if l.kind.isEmpty { l.hands = skin }; return l }; func change(_ k: String, _ f: (inout Look) -> Void) { var l = all[k]!; f(&l); all[k] = l }
        switch s {
        case .spring:
            change("clockmaker") { $0.coat = c(0.44, 0.40, 0.33); $0.scarf = white }; change("postwoman") { $0.scarf = blue }; change("watchman") { $0.scarf = $0.coat }; change("girl") { $0.hat = "none"; $0.coat = c(0.92, 0.74, 0.26) }; change("boy") { $0.hat = "none"; $0.coat = c(0.34, 0.54, 0.34); $0.scarf = white }; change("teacher") { $0.hat = "none"; $0.coat = c(0.64, 0.42, 0.52); $0.legs = c(0.30, 0.36, 0.46); $0.scarf = white }; change("farmer") { $0.hat = "peak"; $0.hatColour = brown; $0.coat = c(0.42, 0.46, 0.52) }; change("old") { $0.hatColour = c(0.86, 0.76, 0.56) }; change("writer") { $0.coat = c(0.32, 0.30, 0.30); $0.scarf = grey }; change("duck") { $0.hatColour = c(0.46, 0.34, 0.24); $0.young = 3 }
        case .summer:
            change("baker") { $0.arms = skin; $0.scarf = white }; change("clockmaker") { $0.coat = c(0.52, 0.40, 0.28); $0.arms = linen; $0.scarf = linen; $0.hat = "wide"; $0.hatColour = straw }; change("postwoman") { $0.coat = c(0.46, 0.62, 0.84); $0.arms = skin; $0.legs = c(0.24, 0.30, 0.44); $0.scarf = white }; change("watchman") { $0.coat = c(0.74, 0.72, 0.62); $0.scarf = linen; $0.hatColour = straw }; change("girl") { $0.hat = "none"; $0.coat = c(0.95, 0.84, 0.36); $0.legs = c(0.95, 0.84, 0.36); $0.arms = skin; $0.skirt = true; $0.scarf = white }; change("boy") { $0.hat = "none"; $0.coat = c(0.86, 0.30, 0.24); $0.arms = skin; $0.legs = c(0.34, 0.46, 0.66); $0.scarf = white }
            change("teacher") { $0.hat = "wide"; $0.hatColour = straw; $0.coat = linen; $0.arms = skin; $0.legs = c(0.36, 0.52, 0.74); $0.scarf = white }; change("farmer") { $0.hat = "wide"; $0.hatColour = straw; $0.coat = c(0.34, 0.46, 0.66); $0.arms = skin; $0.scarf = linen }; change("old") { $0.hat = "wide"; $0.hatColour = linen; $0.coat = c(0.64, 0.50, 0.68); $0.legs = c(0.44, 0.36, 0.50); $0.scarf = white }; change("writer") { $0.coat = linen; $0.legs = c(0.42, 0.38, 0.33); $0.scarf = linen }; change("vicar") { $0.hat = "wide"; $0.hatColour = straw }; change("duck") { $0.hatColour = c(0.46, 0.34, 0.24); $0.young = 3; $0.grown = 1.45 }
        default:
            change("clockmaker") { $0.coat = c(0.36, 0.26, 0.20) }; change("girl") { $0.hat = "wide"; $0.hatColour = yellow; $0.coat = yellow; $0.legs = red; $0.scarf = white }; change("boy") { $0.hatColour = c(0.90, 0.46, 0.14); $0.scarf = c(0.90, 0.46, 0.14) }; change("teacher") { $0.hat = "cap"; $0.hatColour = c(0.52, 0.16, 0.20); $0.coat = c(0.64, 0.32, 0.18); $0.legs = c(0.30, 0.24, 0.22) }; change("farmer") { $0.hat = "peak"; $0.hatColour = c(0.30, 0.34, 0.26); $0.coat = c(0.38, 0.40, 0.28) }; change("old") { $0.hatColour = c(0.68, 0.34, 0.18) }
        }
        made[s] = all; return all
    }

    // stride: how far into its steps; walks, works: how much it does so (0 – 1)
    func shapes(stride: Float, walks: Float, works: Float, time: Float, swims: Bool = false) -> [Shape] {
        var out: [Shape] = []; func put(_ k: Kind, _ a: F3, _ b: F3, _ r: Float, _ c: F3, shines: Float = 0) { out.append(Shape(a: F4(a, k.rawValue), b: F4(b, r), c: F4(c, shines))) }
        func capsule(_ a: F3, _ b: F3, _ r: Float, _ c: F3) { put(.capsule, a, b, r, c) }; func egg(_ a: F3, _ r: F3, _ c: F3) { put(.egg, a, r, 0, c) }; func ball(_ a: F3, _ r: Float, _ c: F3) { put(.egg, a, F3(repeating: r), 0, c) }
        let swing = sin(stride) * walks, lift = cos(stride) * walks, bob = abs(cos(stride)) * 0.35 * walks + sin(time * 1.6) * 0.06, black = Look.black, skin = Look.skin
        if kind == "cow" {
            // (it looks for something in the grass when it stands, and looks up now and then)
            capsule(F3(-6, 0, 10.6), F3(6, 0, 11), 4.4, coat); ball(F3(7.6, 0, 12.4), 2.9, coat); for (x, y, z, r) in [(Float(-4.4), Float(2.6), Float(11.8), Float(3.0)), (3.4, -2.8, 11.4, 3.2), (-1.2, -2.9, 9.0, 2.5), (6.4, 2.0, 11.8, 2.8), (-7.6, -1.2, 12.0, 2.9)] { ball(F3(x, y, z), r, spots) }
            for (x, s, q) in [(Float(6), Float(1), Float(0)), (6, -1, .pi), (-6, 1, .pi), (-6, -1, 0)] { let step = sin(stride + q) * 2.4 * walks, up = max(0, cos(stride + q)) * 1.1 * walks; capsule(F3(x, s * 2.4, 8), F3(x + step, s * 2.5, 0.9 + up), 1.15, coat * 0.92); ball(F3(x + step + 0.2, s * 2.5, 0.8 + up), 1.25, black) }
            let eats = (1 - walks) * min(1, max(0, 0.75 + 1.6 * sin(time * 0.17 + tall * 9))), low = F3(12.6, 0, 3.4 + 0.5 * sin(time * 2.1) * eats), high = F3(12.6, 0, 14.6), head = high + (low - high) * eats; capsule(F3(8, 0, 12.6), head, 1.9, coat); egg(head + F3(0.6, 0, 0.2), F3(2.9, 2.0, 2.1), spots); egg(head + F3(2.9, 0, -0.7), F3(1.4, 1.6, 1.3), F3(0.92, 0.70, 0.66))
            for s in [Float(-1), 1] { capsule(head + F3(-0.6, s * 1.6, 1.6), head + F3(-0.2, s * 2.6, 3.4), 0.45, Look.white); egg(head + F3(-1.0, s * 2.8, 0.8 + 0.2 * sin(time * 1.9 + s)), F3(0.7, 1.4, 0.8), coat); ball(head + F3(1.4, s * 1.75, 0.8), 0.5, black) }; ball(F3(-4.2, 0, 6.2), 1.9, F3(0.92, 0.70, 0.66)); let tail = sin(time * 1.7) * 1.8 + swing; capsule(F3(-10.2, 0, 12.4), F3(-11, tail * 0.6, 7.6), 0.42, coat * 0.9); capsule(F3(-11, tail * 0.6, 7.6), F3(-10.8, tail, 4.9), 0.42, coat * 0.9); ball(F3(-10.8, tail, 4.5), 0.9, spots); return out
        }
        if kind == "duck" {
            let dips = swims ? max(0, sin(time * 0.31) * 6 - 5.2) : 0; egg(F3(0, 0, 1.6), F3(4.3, 2.5, 2.1), coat); egg(F3(-0.6, 1.5, 2.2), F3(2.9, 1.2, 1.4), coat * 0.8); egg(F3(-0.6, -1.5, 2.2), F3(2.9, 1.2, 1.4), coat * 0.8); capsule(F3(-3.4, 0, 2.2), F3(-5.2, 0, 3.6), 0.8, Look.white); let head = F3(4.1 + dips * 1.2, 0, 5.9 - dips * 4.5); capsule(F3(3.0, 0, 2.6), head - F3(0.3, 0, 0.9), 1.1, Look.white * 0.9); ball(head, 1.65, hatColour); egg(head + F3(1.9, 0, -0.4), F3(1.2, 0.9, 0.45), F3(0.94, 0.70, 0.18)); for s in [Float(-1), 1] { ball(head + F3(0.8, s * 1.25, 0.4), 0.36, black) }
            for i in 0..<young { let k = Float(i), x = -9.6 * (0.7 + 0.3 * grown) - k * 4.6 * grown, y = sin(stride * 0.5 - k * 1.1) * 1.1, z = 0.8 + sin(time * 3.1 + k * 2) * 0.12, g = grown, y2 = Look.yellow * (grown > 1.2 ? 0.72 : 1); egg(F3(x, y, z), F3(1.7, 1.2, 1.1) * g, y2); ball(F3(x + 1.3 * g, y, z + 1.4 * g), 0.95 * g, y2); egg(F3(x + 2.3 * g, y, z + 1.3 * g), F3(0.5, 0.4, 0.22) * g, F3(0.94, 0.52, 0.16)) }; return out
        }
        if kind != "" {
            let cat = kind == "cat", fox = kind == "fox", l: Float = 5, z: Float = 5.2; capsule(F3(-l * 0.8, 0, z), F3(l * 0.8, 0, z + 0.3), cat ? 1.9 : 2.2, coat)
            for (x, s, q) in [(l * 0.7, Float(1), Float(0)), (l * 0.7, -1, .pi), (-l * 0.7, 1, .pi), (-l * 0.7, -1, 0)] { let step = sin(stride + q) * 2.2 * walks, up = max(0, cos(stride + q)) * 0.9 * walks; capsule(F3(x, s * 1.2, z - 1), F3(x + step, s * 1.3, 0.6 + up), 0.75, fox ? black : coat * 0.85) }
            egg(F3(l + 1.4, 0, z + 2.6), F3(2.3, 1.9, 2.0), coat); egg(F3(l + 3.4, 0, z + 2.0), F3(1.6, 0.9, 0.9), fox || cat ? Look.white : coat * 0.7); ball(F3(l + 4.9, 0, z + 2.3), 0.42, black)
            for s in [Float(-1), 1] { capsule(F3(l + 0.9, s * 1.2, z + 4), F3(l + 0.7, s * 1.5, z + 5.4), 0.6, legs); ball(F3(l + 3.0, s * 1.0, z + 3.2), 0.36, black) }
            let wag = walks > 0.5 ? swing : sin(time * (kind == "dog" ? 7 : 1.3)) * 1.5; capsule(F3(-l, 0, z + 0.6), F3(-l - (fox ? 4.6 : 3.2), wag, cat ? z + 5 : fox ? z - 0.6 : z + 3.2), fox ? 1.5 : 0.75, coat); if fox { ball(F3(-l - 5.0, wag, z - 0.7), 1.3, Look.white) }; if kind == "dog" { put(.wheel, F3(l - 0.2, 0, z + 1), F3(2.7, 0.5, 0), 0, scarf) }; return out
        }
        for s in [Float(-1), 1] { let foot = F3(s * swing * 3.0, s * 1.5, max(0, s * lift) * 1.2); if !skirt { let hip = F3(0, s * 1.4, 6.5 + bob), knee = (hip + foot) * 0.5 + F3(0.5 * walks, 0, 0.7); capsule(hip, knee, 1.3, legs); capsule(knee, foot + F3(0, 0, 1.4), 1.15, legs) }; egg(foot + F3(0.7, 0, 0.9), F3(2.0, 1.2, 1.1), black) }
        let up = F3(0, 0, bob); if skirt { put(.cone, F3(0, 0, 1.4), F3(3.7, 2.2, 7), 0, legs) }
        put(.cone, F3(0, 0, 5.2) + up, F3(3.3, 2.3, 6.8), 0, coat); ball(F3(0, 0, 11.6) + up, 2.5, coat); put(.ring, F3(-0.1, 0, 12.6) + up, F3(1.9, 0.9, 0), 0, scarf); if scarf != Look.white && hat != "shawl" && hands == nil { capsule(F3(1.9, 1.0, 12.4) + up, F3(2.7, 1.5, 8.8) + up, 0.62, scarf) }; for k in 0..<3 { ball(F3(2.55 + Float(2 - k) * 0.18, -0.1, 7.6 + Float(k) * 1.5) + up, 0.26, coat.x > 0.8 ? Look.grey : F3(0.8, 0.7, 0.45)) }
        for s in [Float(-1), 1] {
            let u = 0.5 + 0.5 * sin(stride), busy = F3(4.4, s * 1.8, 7.4 + 4.0 * u); var hand = F3(-s * swing * 2.6 + 0.4, s * 3.5, 6.8); hand += (busy - hand) * works; if swims { hand = F3(3.6 + 1.6 * cos(stride), s * (3.4 + 1.6 * sin(stride)), 11.6) }; let held = (has == "lantern" || has == "basket") && s < 0 && works < 0.5 && !swims; if held { hand = F3(1.8, -3.5, has == "lantern" ? 8.6 : 7.0) }; hand += up; let shoulder = F3(0, s * 2.4, 11.4) + up, elbow = (shoulder + hand) * 0.5 + F3(-0.7, s * 0.5, -0.3)
            let sleeve = (arms ?? coat) * (arms == nil ? 0.94 : 1); capsule(shoulder, elbow, 1.05, sleeve); capsule(elbow, hand, 0.95, sleeve); ball(hand, 1.05, hands ?? scarf); guard held else { continue }
            if has == "lantern" { put(.box, hand + F3(0.6, 0, -2.6), F3(0.9, 0.9, 1.3), 0.3, F3(1, 0.8, 0.45), shines: 1); put(.cylinder, hand + F3(0.6, 0, -1.1), F3(1.2, 0.35, 0), 0, black); put(.cylinder, hand + F3(0.6, 0, -4.1), F3(1.2, 0.3, 0), 0, black) } else { egg(hand + F3(0.4, -0.3, -2.0), F3(2.1, 1.7, 1.4), F3(0.66, 0.46, 0.24)); egg(hand + F3(0.4, -0.3, -1.0), F3(1.7, 1.3, 0.8), Look.white) }
        }
        if has == "bag" && !swims { put(.box, F3(-0.4, 3.6, 7.2) + up, F3(1.9, 0.9, 1.7), 0.5, Look.brown); capsule(F3(0.6, 3.0, 8.4) + up, F3(0.8, -2.2, 12) + up, 0.4, Look.brown) }; if has == "broom" && works > 0.5 { let b = 5.5 + 1.9 * sin(stride); capsule(F3(3.4, 0.4, 12.5), F3(b, 0.8, 1.6), 0.45, F3(0.66, 0.48, 0.28)); egg(F3(b + 0.2, 0.8, 1.2), F3(1.3, 2.0, 1.5), Look.yellow * 0.8) }
        let head = F3(0.3, 0, 16.6) + up; ball(head, 3.35, skin); ball(head + F3(3.2, 0, -0.3), 0.7, skin * 0.92); let shut = fract(time * 0.23 + tall * 7) < 0.03; for s in [Float(-1), 1] { if shut { egg(head + F3(3.05, s * 1.25, 0.6), F3(0.35, 0.6, 0.14), black) } else { ball(head + F3(2.95, s * 1.25, 0.65), 0.52, black) }; egg(head + F3(2.75, s * 1.9, -0.75), F3(0.5, 0.75, 0.6), F3(0.93, 0.55, 0.47)) }; put(.hair, head, F3(), 0, hair); if beard { egg(head + F3(1.9, 0, -2.2), F3(1.7, 2.3, 1.8), hair) } else { egg(head + F3(3.05, 0, -1.6), F3(0.3, 0.75, 0.2), F3(0.70, 0.34, 0.32)) }
        switch hat {
        case "knit": put(.cut, head + F3(-0.2, 0, 0.7), F3(3.85, head.z + 1.2, 0), 0, hatColour); put(.ring, head + F3(-0.2, 0, 1.5), F3(3.5, 0.55, 0), 0, hatColour * 0.9); ball(head + F3(-0.3, 0, 5.0), 1.25, scarf)
        case "cap": put(.cut, head + F3(-0.2, 0, 0.8), F3(3.7, head.z + 1.7, 0), 0, hatColour); egg(head + F3(-0.2, 0, 4.2), F3(3.7, 3.7, 1.6), hatColour)
        case "peak": put(.cylinder, head + F3(-0.2, 0, 2.4), F3(3.5, 0.9, 0), 0, hatColour * 0.8); egg(head + F3(-0.2, 0, 3.4), F3(3.9, 3.9, 1.5), hatColour); egg(head + F3(2.9, 0, 1.75), F3(2.0, 2.4, 0.42), black)
        case "tall": put(.cylinder, head + F3(-0.2, 0, 4.4), F3(2.7, 2.6, 0), 0, hatColour); put(.cylinder, head + F3(-0.2, 0, 2.7), F3(2.78, 0.45, 0), 0, F3(0.45, 0.16, 0.16)); put(.cylinder, head + F3(-0.2, 0, 2.0), F3(4.3, 0.4, 0), 0, hatColour)
        case "wide": egg(head + F3(-0.2, 0, 3.0), F3(3.2, 3.2, 2.4), hatColour); put(.cylinder, head + F3(-0.2, 0, 2.0), F3(5.0, 0.4, 0), 0, hatColour)
        case "fur": put(.cut, head + F3(-0.3, 0, 1.0), F3(4.2, head.z + 0.9, 0), 0, hatColour); for s in [Float(-1), 1] { egg(head + F3(-0.2, s * 3.2, -0.8), F3(1.7, 0.9, 2.2), hatColour) }
        case "shawl": put(.shawl, head, F3(), 0, hatColour); default: break }
        return out
    }
    static func car(engine: Bool, time: Float, turn: Float) -> [Shape] {
        var out: [Shape] = []; func put(_ k: Kind, _ a: F3, _ b: F3, _ r: Float, _ c: F3, shines: Float = 0) { out.append(Shape(a: F4(a, k.rawValue), b: F4(b, r), c: F4(c, shines))) }; let coat = engine ? c(0.18, 0.26, 0.22) : c(0.46, 0.18, 0.14)
        for x in [Float(-20), -11, 11, 20] { for s in [Float(-1), 1] { put(.wheel, F3(x, s * 6, 3.6), F3(3.5, 0.8, 1), 0, black * 0.8) } }; put(.box, F3(0, 0, 6.6), F3(29, 6, 1.4), 0.4, black)
        if engine {
            put(.boiler, F3(8, 0, 13), F3(5.6, 18, 0), 0, coat); for x in [Float(-4), 8, 20] { put(.boiler, F3(x, 0, 13), F3(5.9, 0.6, 0), 0, yellow) }; put(.cylinder, F3(20, 0, 21), F3(2.1, 4, 0), 0, black); put(.cylinder, F3(20, 0, 25), F3(2.9, 0.9, 0), 0, red); put(.egg, F3(8, 0, 19), F3(2.4, 2.4, 2.4), 0, yellow); put(.box, F3(-18, 0, 15), F3(8.5, 6.6, 8), 0.6, coat); put(.box, F3(-18, 0, 24), F3(10, 7.6, 0.9), 0.5, white)
            for s in [Float(-1), 1] { put(.box, F3(-18, s * 6.4, 18), F3(4, 0.6, 2.8), 0.2, F3(1, 0.8, 0.45), shines: 1) }; put(.egg, F3(26.6, 0, 16), F3(1.7, 1.7, 1.7), 0, F3(1, 0.86, 0.6), shines: 2)
        } else {
            put(.box, F3(0, 0, 14.4), F3(28.5, 6.8, 6.8), 0.8, coat); put(.box, F3(0, 0, 11.2), F3(28.7, 7.0, 0.5), 0.1, yellow); put(.box, F3(0, 0, 22), F3(29.5, 7.6, 1.2), 0.8, white); for k in 0..<7 { for s in [Float(-1), 1] { put(.box, F3(-22 + Float(k) * 7.35, s * 6.6, 16.4), F3(2.3, 0.6, 2.5), 0.2, F3(1, 0.8, 0.45), shines: 1) } }
        }
        return out
    }
}
func fract(_ x: Float) -> Float { x - x.rounded(.down) }
