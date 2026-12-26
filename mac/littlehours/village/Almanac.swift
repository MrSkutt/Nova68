// What time it is in the village, where the sun and the moon stand, how the sky is and what the weather does: as in
// HD/examples/asm/littlehours/littlehours.s (`heavens` and `weather`), so that it is the same evening in both
import Foundation
import simd

typealias F3 = SIMD3<Float>
typealias F4 = SIMD4<Float>

struct Almanac {
    var days = 0                                    // since 1 January 1970, by the clock on the wall
    var seconds = 0.0                               // since midnight
    var latitude = 59.0

    var minute: Int { Int(seconds / 60) }
    var date: DateComponents { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c.dateComponents([.year, .month, .day, .weekday], from: Date(timeIntervalSince1970: Double(days) * 86400)) }
    mutating func set(_ when: Date) { let s = when.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: when)); days = Int((s / 86400).rounded(.down)); seconds = s - Double(days) * 86400 }
    mutating func add(_ s: Double) { seconds += s; while seconds >= 86400 { seconds -= 86400; days += 1 }; while seconds < 0 { seconds += 86400; days -= 1 } }

    // ── The sun and the moon ──
    private var d2000: Double { Double(days) - 10957.5 + seconds / 86400 }
    private var sunLong: Double { let d = d2000; return 280.46 + 0.9856474 * d + 1.915 * sin((357.528 + 0.98560028 * d) * .pi / 180) }
    private func stands(_ longitude: Double, _ hour: Double) -> (up: Double, part: Double) {
        let s = 0.397777 * sin(longitude * .pi / 180), c = sqrt(1 - s * s), lat = latitude * .pi / 180, h = cos(hour) * c * cos(lat) + s * sin(lat), half = acos(-min(0.985, max(-0.985, s / c * tan(lat))))
        return (asin(min(1, max(-1, h))) * 180 / .pi, (hour + half) / half * 0.5)
    }
    var sun: (up: Double, part: Double) { stands(sunLong, seconds / 13750.987 - .pi) }                    // degrees over the horizon; how far of its day has gone: 0 it rises, 1 it sets
    var moonAge: Double { let a = (d2000 - 5.597) / 29.530589; return a - a.rounded(.down) }               // 0 new, 0.5 full
    var moon: (up: Double, part: Double) { var h = seconds / 13750.987 - .pi - 2 * .pi * moonAge; if h < -.pi { h += 2 * .pi }; return stands(sunLong + 360 * moonAge, h) }
    // Where the light comes from when so much of that day has gone, as make_village.cs has it (Baker.Sun)
    static func way(_ part: Double, declination: Double) -> F3 {
        let lat = 59.3 * Double.pi / 180, dec = declination * .pi / 180, hour = (part - 0.5) * 2 * acos(-tan(lat) * tan(dec)), up = sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(hour)
        return simd_normalize(F3(Float(-cos(dec) * sin(hour)), Float(-(sin(lat) * cos(dec) * cos(hour) - cos(lat) * sin(dec))), Float(max(up, 0.035) + 0.03)))
    }

    // ── The weather ── (every other hour has its own, and it goes slowly from one to the next)
    var wanted: (cloudy: Double, snowing: Double)?
    var weather: (cloudy: Double, snowing: Double) {
        if let wanted { return wanted }; let from = [0.45, 0.56, 0.68, 0.50][season.rawValue]; let date = date, eve = date.month == 12 && date.day == 24, slot = Int(seconds / 7200), t = seconds / 7200 - Double(slot)
        func hour(_ h: Int) -> (Double, Double) { var x = UInt32(truncatingIfNeeded: h) &* 0x9E3779B1; x ^= x >> 15; x = x &* 0x85EBCA77; var c = Double(x >> 16 & 255) * 0.0082 - 0.62; if eve && h % 12 >= 7 { c = 0.72 }; c = min(1, max(0, c)); return (c, max(0, (c - from) * 1.9)) }
        let a = hour(days * 12 + slot), b = hour(days * 12 + slot + 1), clear = turn.map { min(1, max(0, (7200 - abs($0)) / 3600)) } ?? 0      // (at the turn of the year it clears up, for the fireworks)
        return ((a.0 + (b.0 - a.0) * t) * (1 - clear) + 0.12 * clear, (a.1 + (b.1 - a.1) * t) * (1 - clear))
    }
    // Seconds from the turn of the year (less than 0 before it) on New Year's Eve and New Year's Day; nil on other days
    var turn: Double? { let d = date; if d.month == 12 && d.day == 31 { return seconds - 86400 }; if d.month == 1 && d.day == 1 { return seconds }; return nil }

    // Mist over the pond, some mornings and evenings: after a clear night, but not in the winter
    var mist: Double { if season == .winter { return 0 }; var x = UInt32(truncatingIfNeeded: days &* 3 + (seconds < 43200 ? 0 : 1)) &* 0x9E3779B1; x ^= x >> 15; x = x &* 0x85EBCA77; let much = Double(x >> 16 & 255) / 255; guard much > (seconds < 43200 ? 0.35 : 0.7) else { return 0 }; let up = sun.up; return min(1, max(0, 1 - abs(up - 1) / 9)) * (0.5 + 0.5 * much) * max(0, 1 - weather.snowing * 3) }
    // The northern lights: some nights, when it is dark and clear; stronger before midnight than after
    var north: Double {
        if let wantedNorth { return wantedNorth }; let night = days - (seconds < 43200 ? 1 : 0); var x = UInt32(truncatingIfNeeded: night) &* 0x9E3779B1; x ^= x >> 15; x = x &* 0x85EBCA77; let much = Double(x >> 16 & 255) / 255; guard much > 0.62, season != .summer else { return 0 }
        let h = seconds / 3600, late = h < 12 ? h + 24 : h, clear = max(0, 1 - weather.cloudy * 1.6), dark = min(1, max(0, (sun.up + 9) * -0.3)); return min(1, (much - 0.45) * 1.9) * clear * dark * max(0, 1 - abs(late - 22.6) / 5.5)
    }
    var wantedNorth: Double?

    // ── The sky ── by how high the sun stands, degrees: the sun's light, the sky's, and the sky itself at its top and its foot
    static let skies: [[Double]] = [
        [-90, 0, 0, 0, 0.064, 0.088, 0.17, 0.0098, 0.0144, 0.0399, 0.0297, 0.0468, 0.1049], [-18, 0, 0, 0, 0.064, 0.088, 0.17, 0.0098, 0.0144, 0.0399, 0.0297, 0.0468, 0.1049], [-10, 0, 0, 0, 0.075, 0.1, 0.19, 0.0197, 0.0331, 0.0973, 0.0825, 0.1125, 0.2301], [-6, 0, 0, 0, 0.13, 0.15, 0.27, 0.0468, 0.068, 0.1943, 0.3514, 0.2681, 0.3514],
        [-3, 0, 0, 0, 0.21, 0.21, 0.35, 0.0973, 0.128, 0.3084, 0.9769, 0.4472, 0.3741], [0, 0.26, 0.09, 0.05, 0.29, 0.29, 0.43, 0.1771, 0.2488, 0.5152, 1.7157, 0.6242, 0.3975], [2, 0.74, 0.38, 0.2, 0.31, 0.34, 0.48, 0.2301, 0.3741, 0.7351, 1.9327, 0.8691, 0.5597], [5, 1.2, 0.84, 0.52, 0.33, 0.4, 0.56, 0.2681, 0.4735, 0.9769, 1.3679, 1.1063, 0.9769],
        [9, 1.45, 1.2, 0.9, 0.34, 0.44, 0.62, 0.2879, 0.5297, 1.1063, 1.0383, 1.2685, 1.4855], [30, 1.7, 1.55, 1.32, 0.38, 0.47, 0.64, 0.2301, 0.4735, 1.1823, 0.7768, 1.1063, 1.6295], [100, 1.7, 1.55, 1.32, 0.38, 0.47, 0.64, 0.2301, 0.4735, 1.1823, 0.7768, 1.1063, 1.6295],
    ]
    struct Sky { var light = F3(), air = F3(), top = F3(), foot = F3(); var part = 0.5; var sunlit = true }
    var sky: Sky {
        var up = sun.up; let night = up; if season == .summer && up < 1 { up = (up - 1) * 0.62 + 1 }                                         // (the nights are light in the summer)
        let k = Almanac.skies.lastIndex { $0[0] <= up } ?? 0, a = Almanac.skies[k], b = Almanac.skies[min(k + 1, Almanac.skies.count - 1)], t = Float(a[0] == b[0] ? 0 : (up - a[0]) / (b[0] - a[0]))
        func at(_ i: Int) -> F3 { let p = F3(Float(a[i]), Float(a[i + 1]), Float(a[i + 2])), q = F3(Float(b[i]), Float(b[i + 1]), Float(b[i + 2])); return p + (q - p) * t }
        var s = Sky(light: at(1), air: at(4), top: at(7), foot: at(10), part: sun.part); let c = Float(weather.cloudy); if season != .winter { s.air *= 1 + Float(min(0.85, max(0, night * -0.14))) }                  // (without snow it is darker: more light, as one gets used to it)
        s.air += s.light * (c * 0.36); s.light *= 1 - 0.94 * c
        up = night; let grey: Float = up < -4 ? 0.30 : 0.72; func greyer(_ v: F3) -> F3 { let m = (v.x + v.y + v.z) / 3; return v + (F3(repeating: m) - v) * (grey * c) }; s.air = greyer(s.air); s.top = greyer(s.top); s.foot = greyer(s.foot)
        if up < -3 { let m = moon; s.part = m.part; s.sunlit = false; let much = m.up <= 0 ? 0 : min(1, m.up * 0.06) * min(1, (up + 3) * -0.2) * (0.5 - 0.5 * cos(moonAge * 2 * .pi)) * (1 - 0.9 * weather.cloudy) * (season == .winter ? 1 : 1.8); s.light = F3(0.075, 0.10, 0.165) * Float(much) }
        return s
    }
    var told: String { let d = date; return "\(["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][d.weekday! - 1]) \(d.day!) \(["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][d.month! - 1])   \(minute / 60).\(String(format: "%02d", minute % 60))" }
}
