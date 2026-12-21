import Foundation

/// Everything the app can play. All sounds are original, synthesized in code in the spirit of an
/// early-90s Macintosh: mono, 22,254 Hz, 8-bit, square and triangle waves with a little noise.
enum SoundCue: String, CaseIterable {
    case move, capture, castle, check, promotion, warning, win, lose, draw
}

/// A tiny 8-bit synthesizer. Pure Swift (no audio APIs), so it can be checked anywhere.
enum SoundSynth {
    /// The classic Macintosh sound hardware rate.
    static let sampleRate: Double = 22_254

    enum Wave {
        case square
        case pulse(Double)      // duty cycle, e.g. 0.25
        case triangle
        case noise
    }

    /// One note of a voice. `freq` 0 is a rest. `bend` multiplies the pitch over the note's length.
    struct Note {
        var freq: Double
        var dur: Double
        var wave: Wave = .square
        var vol: Double = 0.5
        var bend: Double = 1
        /// Fraction of `dur` that sounds before the note is released (the rest is silence).
        var gate: Double = 1
    }

    /// Notes played one after another; a sound is several voices mixed together.
    typealias Voice = [Note]

    // MARK: Note names

    /// "C5" -> 523.25 Hz (A4 = 440). Accepts sharps ("F#4") and flats ("Bb3").
    static func pitch(_ name: String) -> Double {
        let semis: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        var chars = Array(name)
        guard let first = chars.first, var n = semis[first] else { return 0 }
        chars.removeFirst()
        if chars.first == "#" { n += 1; chars.removeFirst() }
        if chars.first == "b" { n -= 1; chars.removeFirst() }
        let octave = Int(String(chars)) ?? 4
        let midi = (octave + 1) * 12 + n
        return 440 * pow(2, Double(midi - 69) / 12)
    }

    /// Builds a voice from "C5:0.75 E5:0.25 R:1" (note:beats; R is a rest) at `bpm`.
    static func line(_ text: String, bpm: Double, wave: Wave, vol: Double, gate: Double = 0.85) -> Voice {
        let beat = 60 / bpm
        return text.split(separator: " ").map { token in
            let parts = token.split(separator: ":")
            let name = String(parts[0])
            let beats = parts.count > 1 ? Double(parts[1]) ?? 1 : 1
            return Note(freq: name == "R" ? 0 : pitch(name), dur: beats * beat, wave: wave, vol: vol, gate: gate)
        }
    }

    // MARK: The sounds

    static func voices(for cue: SoundCue) -> [Voice] {
        switch cue {
        case .move:
            // A short wooden "tock".
            return [[Note(freq: 150, dur: 0.06, wave: .square, vol: 0.45, bend: 0.55)],
                    [Note(freq: 1, dur: 0.012, wave: .noise, vol: 0.35)]]
        case .capture:
            // A crunchier tock.
            return [[Note(freq: 120, dur: 0.09, wave: .square, vol: 0.5, bend: 0.5)],
                    [Note(freq: 1, dur: 0.08, wave: .noise, vol: 0.45)]]
        case .castle:
            let tock = Note(freq: 150, dur: 0.06, wave: .square, vol: 0.45, bend: 0.55)
            let click = Note(freq: 1, dur: 0.012, wave: .noise, vol: 0.35)
            let gap = Note(freq: 0, dur: 0.07)
            return [[tock, gap, Note(freq: 170, dur: 0.06, wave: .square, vol: 0.45, bend: 0.55)],
                    [click, Note(freq: 0, dur: 0.118), click]]
        case .check:
            // A two-tone alert.
            return [[Note(freq: 880, dur: 0.09, wave: .pulse(0.5), vol: 0.35),
                     Note(freq: 0, dur: 0.03),
                     Note(freq: 660, dur: 0.14, wave: .pulse(0.5), vol: 0.35)]]
        case .promotion:
            return [line("C5:0.25 E5:0.25 G5:0.25 C6:0.6", bpm: 220, wave: .pulse(0.25), vol: 0.35, gate: 0.9)]
        case .warning:
            // A low "bonk".
            return [[Note(freq: 220, dur: 0.2, wave: .triangle, vol: 0.7, bend: 0.5)],
                    [Note(freq: 110, dur: 0.16, wave: .square, vol: 0.18, bend: 0.6)]]
        case .lose:
            // "Wah, wah, wah, wahhh."
            return [[Note(freq: pitch("G4"), dur: 0.32, wave: .square, vol: 0.3, bend: 0.97, gate: 0.9),
                     Note(freq: pitch("F#4"), dur: 0.32, wave: .square, vol: 0.3, bend: 0.97, gate: 0.9),
                     Note(freq: pitch("F4"), dur: 0.32, wave: .square, vol: 0.3, bend: 0.97, gate: 0.9),
                     Note(freq: pitch("E4"), dur: 0.9, wave: .square, vol: 0.3, bend: 0.94)],
                    line("C3:1 B2:1 Bb2:1 A2:2.8", bpm: 187.5, wave: .triangle, vol: 0.5, gate: 0.9)]
        case .draw:
            return [[Note(freq: pitch("E5"), dur: 0.18, wave: .triangle, vol: 0.6, gate: 0.9),
                     Note(freq: pitch("C5"), dur: 0.45, wave: .triangle, vol: 0.6)]]
        case .win:
            return winSong
        }
    }

    /// An original, jaunty victory tune: 8 bars of 2/4 in C major at 150 BPM, a pulse-wave melody
    /// with a bouncy dotted rhythm over an oom-pah triangle bass, ending in a little trill.
    static var winSong: [Voice] {
        let bpm = 150.0
        let melody = [
            "C5:0.75 E5:0.25 G5:0.75 E5:0.25",
            "A5:0.75 G5:0.25 E5:1",
            "F5:0.75 A5:0.25 G5:0.75 F5:0.25",
            "E5:0.75 D5:0.25 C5:0.5 G4:0.5",
            "C5:0.75 E5:0.25 G5:0.75 C6:0.25",
            "B5:0.75 A5:0.25 G5:1",
            "G5:0.5 F5:0.5 D5:0.5 B4:0.5",
        ].joined(separator: " ")
        var lead = line(melody, bpm: bpm, wave: .pulse(0.25), vol: 0.3)
        // Final bar: a quick run up, a trill, and a held top C.
        lead += line("C5:0.1667 E5:0.1667 G5:0.1666", bpm: bpm, wave: .pulse(0.25), vol: 0.3, gate: 0.9)
        lead += line("C6:0.0833 D6:0.0833 C6:0.0833 D6:0.0833 C6:0.0833 D6:0.0835", bpm: bpm, wave: .pulse(0.25), vol: 0.28, gate: 1)
        lead += line("C6:1.5", bpm: bpm, wave: .pulse(0.25), vol: 0.3, gate: 1)

        let bass = line([
            "C3:0.5 G3:0.5 C3:0.5 G3:0.5",
            "A2:0.5 E3:0.5 A2:0.5 E3:0.5",
            "F2:0.5 C3:0.5 F2:0.5 C3:0.5",
            "C3:0.5 G3:0.5 G2:0.5 B2:0.5",
            "C3:0.5 G3:0.5 C3:0.5 G3:0.5",
            "G2:0.5 D3:0.5 G2:0.5 D3:0.5",
            "G2:0.5 D3:0.5 G2:0.5 B2:0.5",
            "C3:0.5 G3:0.5 C3:1.5",
        ].joined(separator: " "), bpm: bpm, wave: .triangle, vol: 0.55, gate: 0.7)

        // A soft brush on every beat for bounce.
        let beat = 60 / bpm
        var drum: Voice = []
        for i in 0..<16 {
            drum.append(Note(freq: 1, dur: 0.025, wave: .noise, vol: i % 2 == 0 ? 0.16 : 0.09))
            drum.append(Note(freq: 0, dur: beat - 0.025))
        }
        return [lead, bass, drum]
    }

    // MARK: Rendering

    private static var cache: [SoundCue: [Float]] = [:]

    /// Samples in -1...1 at `sampleRate`, quantized to 8 bits.
    static func samples(for cue: SoundCue) -> [Float] {
        if let s = cache[cue] { return s }
        let s = render(voices(for: cue))
        cache[cue] = s
        return s
    }

    static func render(_ voices: [Voice]) -> [Float] {
        let rate = sampleRate
        let length = voices.map { v in v.reduce(0) { $0 + $1.dur } }.max() ?? 0
        var out = [Float](repeating: 0, count: Int((length + 0.02) * rate))
        var seed: UInt32 = 0x2545F491

        for voice in voices {
            var start = 0
            for note in voice {
                let count = Int(note.dur * rate)
                defer { start += count }
                guard note.freq > 0 else { continue }
                let sounding = max(1, Int(Double(count) * note.gate))
                let attack = min(Int(0.004 * rate), sounding / 4)
                let release = min(Int(0.02 * rate), sounding / 3)
                var phase = 0.0
                var held: Float = 0
                for i in 0..<sounding where start + i < out.count {
                    let t = Double(i) / Double(max(1, count))
                    let f = note.freq * pow(note.bend, t)
                    phase += f / rate
                    phase -= floor(phase)
                    var v: Float
                    switch note.wave {
                    case .square: v = phase < 0.5 ? 1 : -1
                    case .pulse(let duty): v = phase < duty ? 1 : -1
                    case .triangle: v = Float(4 * abs(phase - 0.5) - 1)
                    case .noise:
                        // Sample-and-hold noise at ~11 kHz for a grainy, period-correct hiss.
                        if i % 2 == 0 {
                            seed = seed &* 1_664_525 &+ 1_013_904_223
                            held = Float(seed >> 8) / Float(1 << 23) - 1
                        }
                        v = held
                    }
                    var env: Float = 1
                    if i < attack { env = Float(i) / Float(max(1, attack)) }
                    let tail = sounding - i
                    if tail < release { env = min(env, Float(tail) / Float(max(1, release))) }
                    out[start + i] += v * env * Float(note.vol)
                }
            }
        }

        // Keep the mix out of clipping, then crush to 8 bits like the original hardware.
        let peak = out.map(abs).max() ?? 0
        let gain: Float = peak > 0.85 ? 0.85 / peak : 1
        return out.map { (($0 * gain) * 127).rounded() / 127 }
    }

    /// 8-bit unsigned mono WAV, as an old Mac sound file would be.
    static func wavData(_ samples: [Float]) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let rate = UInt32(sampleRate)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + UInt32(samples.count))
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(rate); u32(rate); u16(1); u16(8)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(samples.count))
        d.append(contentsOf: samples.map { UInt8(clamping: Int(($0 * 127).rounded()) + 128) })
        return d
    }
}
