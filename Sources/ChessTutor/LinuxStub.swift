#if !canImport(SwiftUI)
import ChessCore

// The app is SwiftUI (macOS / iOS). On other platforms only the engine builds;
// this tiny entry point lets `swift build` / `swift test` run there too.
@main
enum ChessTutorStub {
    static func main() {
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
