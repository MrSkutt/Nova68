// The village's sounds, made as they are heard (nothing is recorded): birds by day from spring to autumn, a cuckoo on spring
// mornings, crickets on summer nights, an owl on autumn and winter nights, rain, the wind, the church striking the hours, the
// fireworks at the turn of the year, and on the wedding day (10 July 2027) the bells pealing and a fiddle for the dancers. As HD/examples/asm/littlehours/littlehours.s has rain and birdsong on the sound chip.
// Only the app's window is heard: the desktop and the screen saver are silent.
import AVFoundation
import os

// What the village is like this moment, for the sounds
struct Moment {
    var season = Season.spring, sunUp = 30.0, cloudy = 0.3, falling = 0.0, seconds = 43200.0, bangs = 0, steady = true, day = 0
    init() {}
    init(_ now: Almanac, bangs: Int, steady: Bool) {
        season = now.season; sunUp = now.sun.up; let w = now.weather; cloudy = w.cloudy; falling = w.snowing; seconds = now.seconds; self.bangs = bangs; self.steady = steady
        let d = now.date; day = (d.year ?? 0) * 10000 + (d.month ?? 0) * 100 + (d.day ?? 0)
    }
    var wedding: Bool { day == 20270710 }                                    // (the clockmaker and the teacher: summer.txt)
    var raining: Double { season == .winter ? 0 : min(1, falling * 1.4) }     // (snow falls without a sound)
}

// The sounds themselves: everything is worked out here, sample by sample, so that it can be heard or written to a file alike
final class Ambience {
    let rate: Double
    private var moment = Moment(), lastSeconds = -1.0, lastBangs = 0
    private var seed: UInt32 = 0x6868_1968
    init(rate: Double) { self.rate = rate }

    private func random() -> Double { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return Double(seed) / 4294967296 }
    private func noise() -> Double { random() * 2 - 1 }

    // ── What happens: notes that are playing (a bird's, the owl's, the bell's), each a sine sliding and dying away ──
    private struct Note { var at: Double; var length: Double; var from: Double; var to: Double; var loud: Double; var pan: Double; var phase = 0.0; var shape: Shape; var partials: [(Double, Double, Double)] = [] }    // (partials: ratio, loudness, how fast it dies away)
    private enum Shape { case chirp, flute, hoot, bell, fiddle }
    private var notes: [Note] = [], time = 0.0, nextBird = 2.0, nextOwl = 12.0, nextCuckoo = 10.0, strikes: [Double] = []
    private var pealUntil = -1.0, nextPeal = 0.0, pealStep = 0, nextTune = 0.0
    private var bangs: [(at: Double, pan: Double, far: Double)] = []

    // The moment changes: the church strikes when an hour has gone by (if time goes as it does), the fireworks bang
    func update(_ m: Moment) {
        if m.steady, lastSeconds >= 0 {
            var gone = m.seconds - lastSeconds; if gone < -80000 { gone += 86400 }                     // (over midnight)
            let hour = Int(m.seconds / 3600), was = Int(lastSeconds / 3600)
            if hour != was && gone > 0 && gone < 10 { let n = hour % 12 == 0 ? 12 : hour % 12; strikes = (0..<n).map { time + 0.4 + Double($0) * 2.4 } }
            // the wedding: the bells peal at noon (two hours early, to be on the safe side) and as the two come out
            for at in [12 * 3600.0, 14 * 3600.0 + 45 * 60] where m.wedding && lastSeconds < at && m.seconds >= at && gone < 10 {
                pealUntil = time + 75; nextPeal = time + (at == 12 * 3600 ? 31 : 0.5); pealStep = 0
            }
        } else if !m.steady { strikes = []; pealUntil = -1 }
        if m.bangs > lastBangs { for _ in 0..<min(4, m.bangs - lastBangs) { bangs.append((time + 0.6 + random() * 0.3, random() * 1.4 - 0.7, 0.5 + random() * 0.5)) } }    // (heard a little after they are seen: they are far)
        lastBangs = m.bangs; lastSeconds = m.seconds; moment = m
    }

    // ── The birds ──
    private func birds(_ m: Moment) {
        let day = m.sunUp > -3, morning = m.sunUp > -5 && m.sunUp < 14 && m.seconds < 43200
        var often: Double = [0.08, 0.9, 0.7, 0.18][m.season.rawValue]
        if !day { often = 0 }; if morning { often *= 2.2 }; often *= max(0.1, 1 - m.raining * 1.5) * (1 - 0.4 * m.cloudy)
        if time >= nextBird { nextBird = time + 0.4 + random() * 3 / max(0.05, often); if often > 0.01 { phrase(m) } }
        if m.season == .spring, morning || (m.sunUp > 0 && m.sunUp < 10 && m.seconds > 43200), m.raining < 0.2, time >= nextCuckoo {
            nextCuckoo = time + 25 + random() * 60; let calls = 3 + Int(random() * 5), pan = random() * 1.6 - 0.8
            for k in 0..<calls { let at = time + Double(k) * 1.15; notes.append(Note(at: at, length: 0.32, from: 760, to: 740, loud: 0.05, pan: pan, shape: .hoot)); notes.append(Note(at: at + 0.38, length: 0.46, from: 630, to: 610, loud: 0.045, pan: pan, shape: .hoot)) }
        }
    }
    private func phrase(_ m: Moment) {
        let pan = random() * 1.8 - 0.9, near = 0.4 + random() * 0.6, kind = random()
        var at = time
        if kind < 0.35 {                         // a blackbird: a warbled phrase, low and round
            let base = 1500 + random() * 900
            for _ in 0..<(4 + Int(random() * 5)) { let f = base * (0.8 + random() * 0.7), l = 0.08 + random() * 0.17; notes.append(Note(at: at, length: l, from: f, to: f * (0.85 + random() * 0.35), loud: 0.05 * near, pan: pan, shape: .flute)); at += l + 0.03 + random() * 0.07 }
        } else if kind < 0.65 {                  // a great tit: tee-cher, tee-cher
            let hi = 4600 + random() * 900, lo = hi * 0.72
            for _ in 0..<(2 + Int(random() * 3)) { notes.append(Note(at: at, length: 0.09, from: hi, to: hi * 0.98, loud: 0.03 * near, pan: pan, shape: .chirp)); notes.append(Note(at: at + 0.13, length: 0.11, from: lo, to: lo * 0.96, loud: 0.03 * near, pan: pan, shape: .chirp)); at += 0.34 }
        } else {                                 // a sparrow: chirps
            for _ in 0..<(3 + Int(random() * 5)) { let f = 3300 + random() * 1400; notes.append(Note(at: at, length: 0.035 + random() * 0.03, from: f, to: f * 0.7, loud: 0.028 * near, pan: pan, shape: .chirp)); at += 0.09 + random() * 0.12 }
        }
        _ = m
    }

    // ── The owl, on autumn and winter nights ──
    private func owl(_ m: Moment) {
        guard m.season == .autumn || m.season == .winter, m.sunUp < -8, m.raining < 0.3, time >= nextOwl else { return }
        nextOwl = time + 40 + random() * 90; let pan = random() * 1.4 - 0.7
        notes.append(Note(at: time, length: 0.7, from: 430, to: 400, loud: 0.06, pan: pan, shape: .hoot))
        notes.append(Note(at: time + 1.6, length: 0.25, from: 420, to: 405, loud: 0.04, pan: pan, shape: .hoot))
        notes.append(Note(at: time + 2.0, length: 1.1, from: 425, to: 385, loud: 0.055, pan: pan, shape: .hoot))
    }

    // ── The church's bell: a hum, the strike and the minor third, dying away ──
    private func strike(_ at: Double) {
        notes.append(Note(at: at, length: 7, from: 293, to: 293, loud: 0.2, pan: -0.25, shape: .bell, partials: [(0.5, 0.5, 0.35), (1, 1, 0.6), (1.19, 0.6, 0.9), (1.5, 0.35, 1.2), (2, 0.45, 1.5), (2.52, 0.2, 2.2), (3.01, 0.12, 2.8)]))
    }

    // ── The wedding's bells: six rung in rounds, from the highest down, a pause after each round ──
    private func peal() {
        guard time < pealUntil, time >= nextPeal else { return }
        let bells = [587.0, 494, 440, 370, 330, 294], k = pealStep % 7
        if k < 6 {
            let f = bells[k], pan = -0.45 + Double(k) * 0.08
            notes.append(Note(at: time, length: 3.5, from: f, to: f, loud: 0.07, pan: pan, shape: .bell, partials: [(0.5, 0.35, 0.8), (1, 1, 1.1), (1.2, 0.5, 1.6), (1.5, 0.3, 2), (2, 0.4, 2.4), (2.5, 0.15, 3)]))
        }
        pealStep += 1; nextPeal += 0.3
    }

    // ── The fiddle under the tree: the one tune he knows, a waltz, over and over with a rest between ──
    private static let tune: [(Int, Double)] = [                  // (MIDI, beats), in D: A and B, each twice
        (69, 1), (74, 1), (78, 1), (76, 2), (74, 1), (73, 1), (76, 1), (81, 1), (79, 2), (78, 1),
        (76, 1), (78, 1), (79, 1), (81, 1), (78, 1), (74, 1), (76, 1), (73, 1), (69, 1), (74, 3),
        (78, 1), (81, 1), (78, 1), (79, 1), (83, 1), (79, 1), (78, 1), (74, 1), (78, 1), (76, 3),
        (79, 1), (78, 1), (76, 1), (78, 1), (76, 1), (74, 1), (73, 1), (76, 1), (73, 1), (74, 3)]
    private func fiddle(_ m: Moment) {
        let playing = m.wedding && m.steady && m.seconds >= 15 * 3600 && m.seconds < 17 * 3600
        guard playing, time >= nextTune else { return }
        let beat = 0.34; var at = time + 0.5
        for _ in 0..<2 {
            for half in [0, 20] {
                for _ in 0..<2 {
                    for (midi, beats) in Ambience.tune[half..<(half + 20)] {
                        let f = 440 * pow(2, Double(midi - 69) / 12), l = beats * beat
                        notes.append(Note(at: at, length: l + 0.03, from: f, to: f, loud: 0.045, pan: 0.35, shape: .fiddle)); at += l
                    }
                }
            }
        }
        nextTune = at + 8
    }

    // ── The continuous: rain, the wind, crickets ──
    private var rainLow = (0.0, 0.0), rainHigh = (0.0, 0.0), windLow = (0.0, 0.0, 0.0, 0.0), gust = 0.0, gustTo = 0.0, gustAt = 0.0, crickets = 0.0
    private var drops: [(at: Double, f: Double, pan: Double, y1: Double, y2: Double)] = []
    private var bangLow = (0.0, 0.0), crackle: [(at: Double, pan: Double)] = []

    /// Fills `left` and `right` with the next samples (−1 to 1).
    func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ count: Int) {
        let m = moment, dt = 1 / rate
        // a block's worth of what begins
        birds(m); owl(m); peal(); fiddle(m)
        while let s = strikes.first, s <= time + Double(count) * dt { strikes.removeFirst(); strike(s) }
        let rain = m.raining, wind = min(1, 0.15 + m.cloudy * 0.45 + [0.25, 0.1, 0.0, 0.2][m.season.rawValue] + rain * 0.2)
        let chirping = m.season == .summer && m.sunUp < 2 && rain < 0.2 ? min(1, (2 - m.sunUp) / 6) : 0
        if time >= gustAt { gustAt = time + 2 + random() * 6; gustTo = random() }
        for i in 0..<count {
            var l = 0.0, r = 0.0
            // rain: a hiss, and drops now and then
            if rain > 0.001 {
                let a = 0.13 * rain
                rainLow.0 += (noise() - rainLow.0) * 0.35; rainLow.1 += (noise() - rainLow.1) * 0.35
                rainHigh.0 += (rainLow.0 - rainHigh.0) * 0.02; rainHigh.1 += (rainLow.1 - rainHigh.1) * 0.02
                l += (rainLow.0 - rainHigh.0) * a; r += (rainLow.1 - rainHigh.1) * a
                if random() < rain * 30 * dt { drops.append((time, 1800 + random() * 3000, random() * 2 - 1, 0, 0)) }
            }
            // the wind: low noise that swells and falls
            gust += (gustTo - gust) * 0.00002
            let cut = 0.004 + 0.01 * gust, wv = noise()
            windLow.0 += (wv - windLow.0) * cut; windLow.1 += (windLow.0 - windLow.1) * cut
            windLow.2 += (noise() - windLow.2) * cut; windLow.3 += (windLow.2 - windLow.3) * cut
            let wa = wind * (0.5 + 0.9 * gust) * 0.45
            l += windLow.1 * wa; r += windLow.3 * wa
            // crickets: a high trill in bursts, two of them
            if chirping > 0 {
                crickets += dt
                for (k, pan) in [(0, -0.6), (1, 0.5)] {
                    let t = crickets + Double(k) * 0.23, burst = t.truncatingRemainder(dividingBy: 0.62), pulse = (burst * 32).truncatingRemainder(dividingBy: 1)
                    if burst < 0.13 && pulse < 0.5 { let v = sin(2 * .pi * (4300 + Double(k) * 350) * t) * sin(.pi * pulse * 2) * 0.035 * chirping; l += v * (1 - pan) * 0.5; r += v * (1 + pan) * 0.5 }
                }
            }
            // the notes
            for k in notes.indices where notes[k].at <= time {
                var n = notes[k]; let age = time - n.at
                if age > n.length { continue }
                let p = age / n.length, v: Double
                var f = n.from + (n.to - n.from) * p
                if n.shape == .fiddle { f *= 1 + 0.006 * sin(2 * .pi * 5.6 * age) * min(1, age * 3) }        // (vibrato, as the note goes on)
                switch n.shape {
                case .chirp: v = sin(n.phase) * sin(.pi * p)
                case .flute: v = (sin(n.phase) + 0.15 * sin(2 * n.phase)) * pow(sin(.pi * p), 0.7) * (1 + 0.15 * sin(age * 2 * .pi * 28))
                case .hoot: v = (sin(n.phase) + 0.08 * sin(2 * n.phase)) * pow(sin(.pi * p), 1.5)
                case .bell: v = n.partials.reduce(0.0) { $0 + sin(n.phase * $1.0) * $1.1 * exp(-age * $1.2) } * min(1, age * 400) * 0.4
                case .fiddle:                                                                        // a bowed string: its partials, a soft start and end
                    var sum = 0.0; for h in 1...8 { sum += sin(Double(h) * n.phase) / Double(h) * (h == 2 ? 1.3 : 1) }
                    v = sum * 0.5 * min(1, age / 0.06) * min(1, max(0, n.length - age) / 0.05)
                }
                n.phase += 2 * .pi * f * dt; if n.phase > 2000 * .pi && n.shape != .bell { n.phase -= 2000 * .pi }
                notes[k] = n
                l += v * n.loud * (1 - n.pan) * 0.5; r += v * n.loud * (1 + n.pan) * 0.5
            }
            // drops: a short ring each
            for k in drops.indices {
                let age = time - drops[k].at; if age > 0.03 { continue }
                let v = sin(2 * .pi * drops[k].f * age) * exp(-age * 180) * 0.05 * rain
                l += v * (1 - drops[k].pan) * 0.5; r += v * (1 + drops[k].pan) * 0.5
            }
            // the fireworks: a thump and a burst far away, and crackling after it
            for b in bangs where b.at <= time && time - b.at < 1.2 {
                let age = time - b.at, thump = sin(2 * .pi * (55 + 30 * exp(-age * 9)) * age) * exp(-age * 6) * 0.22 * b.far
                bangLow.0 += (noise() - bangLow.0) * 0.08; let burst = bangLow.0 * exp(-age * 14) * 0.5 * b.far
                l += (thump + burst) * (1 - b.pan) * 0.5; r += (thump + burst) * (1 + b.pan) * 0.5
                if age > 0.25 && random() < 50 * dt * exp(-(age - 0.25) * 2.5) { crackle.append((time, b.pan + random() * 0.6 - 0.3)) }
            }
            for c in crackle where time - c.at < 0.004 { let v = noise() * 0.12; l += v * (1 - c.pan) * 0.5; r += v * (1 + c.pan) * 0.5 }
            // gently held under 1
            left[i] = Float(tanh(l * 1.2)); right[i] = Float(tanh(r * 1.2))
            time += dt
        }
        notes.removeAll { time - $0.at > $0.length }; drops.removeAll { time - $0.at > 0.03 }; bangs.removeAll { time - $0.at > 1.2 }; crackle.removeAll { time - $0.at > 0.004 }
    }
}

// The sounds heard: the ambience on the Mac's output, quiet, and M turns them off or on (kept)
final class Sound {
    private let engine = AVAudioEngine(), ambience: Ambience, lock = OSAllocatedUnfairLock(initialState: Moment()), wanted = OSAllocatedUnfairLock(initialState: false)
    private var node: AVAudioSourceNode?
    static var on: Bool { get { UserDefaults.standard.object(forKey: "sound") as? Bool ?? true } set { UserDefaults.standard.set(newValue, forKey: "sound") } }

    private(set) var rendered = 0                                                     // (samples made, for a trial)
    var running: Bool { engine.isRunning }
    init(volume: Float = 0.7) {
        let format = engine.outputNode.inputFormat(forBus: 0), rate = format.sampleRate > 0 ? format.sampleRate : 48000
        ambience = Ambience(rate: rate)
        let stereo = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
        let node = AVAudioSourceNode(format: stereo) { [unowned self, ambience, lock] _, _, frames, list -> OSStatus in
            self.rendered += Int(frames)
            let buffers = UnsafeMutableAudioBufferListPointer(list), n = Int(frames)
            if let m = lock.withLockIfAvailable({ $0 }) { ambience.update(m) }
            guard buffers.count >= 2, let l = buffers[0].mData?.assumingMemoryBound(to: Float.self), let r = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            ambience.render(l, r, n); return noErr
        }
        self.node = node; engine.attach(node); engine.connect(node, to: engine.mainMixerNode, format: stereo); engine.mainMixerNode.outputVolume = volume
        if Sound.on { start() }
    }
    func update(_ m: Moment) { lock.withLock { $0 = m } }
    func toggle() -> Bool { Sound.on.toggle(); if Sound.on { start() } else { engine.pause() }; return Sound.on }
    func stop() { engine.stop() }
    private func start() { do { try engine.start() } catch { NSLog("Little Hours: no sound: \(error)") } }

    /// For a trial: the sounds of `seconds` from a moment, the clock going on, into a WAV file (16 bits, stereo).
    static func write(_ path: String, from begins: Almanac, seconds: Double, bangsEvery: Double = 0) throws {
        let a = Ambience(rate: 48000), block = 480; var now = begins, bangs = 0, sinceBang = 0.0
        let first = Moment(begins, bangs: 0, steady: true); print(String(format: "%@: sun %.1f°, cloudy %.2f, rain %.2f", begins.told, first.sunUp, first.cloudy, first.raining))
        var pcm = Data(), l = [Float](repeating: 0, count: block), r = [Float](repeating: 0, count: block)
        for _ in 0..<Int(seconds * 100) {
            now.add(0.01); if bangsEvery > 0 { sinceBang += 0.01; if sinceBang >= bangsEvery { sinceBang = 0; bangs += 1 } }
            a.update(Moment(now, bangs: bangs, steady: true)); a.render(&l, &r, block)
            for i in 0..<block { for v in [l[i], r[i]] { var s = Int16(max(-1, min(1, v)) * 32767).littleEndian; withUnsafeBytes(of: &s) { pcm.append(contentsOf: $0) } } }
        }
        var head = Data(); func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { head.append(contentsOf: $0) } }; func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { head.append(contentsOf: $0) } }
        head.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count)); head.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(2); u32(48000); u32(48000 * 4); u16(4); u16(16); head.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count))
        try (head + pcm).write(to: URL(fileURLWithPath: path))
    }
}
