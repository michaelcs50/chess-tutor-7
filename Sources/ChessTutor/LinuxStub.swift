#if !canImport(SwiftUI)
import ChessCore
import Foundation

// The app is SwiftUI (macOS / iOS). On other platforms only the engine builds;
// this tiny entry point lets `swift build` / `swift test` run there too.
@main
enum ChessTutorStub {
    static func main() {
        // `ChessTutor --render-sounds DIR` writes every sound cue as an 8-bit WAV, for listening.
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-sounds"), i + 1 < args.count {
            let dir = URL(fileURLWithPath: args[i + 1])
            for cue in SoundCue.allCases {
                let samples = SoundSynth.samples(for: cue)
                let url = dir.appendingPathComponent("\(cue.rawValue).wav")
                try? SoundSynth.wavData(samples).write(to: url)
                let peak = samples.map(abs).max() ?? 0
                print("\(cue.rawValue): \(String(format: "%.2f", Double(samples.count) / SoundSynth.sampleRate)) s, peak \(String(format: "%.2f", peak))")
            }
            return
        }
        let pos = Position.standard
        let analysis = Engine().analyze(pos, settings: .tutor)
        if let m = analysis.bestMove {
            let note = Tutor.hint(for: m, in: pos, analysis: analysis)
            print(note.headline)
            print("Rule: \(note.rule ?? "")")
            note.reasons.forEach { print(" \u{2022} \($0)") }
            print(note.footer ?? "")
        }
        print("\nChess Tutor's interface requires SwiftUI (macOS 13+ / iOS 16+).")
    }
}
#endif
