#if canImport(SwiftUI)
import SwiftUI
import ChessCore
#if canImport(AppKit)
import AppKit
#endif

@main
struct ChessTutorApp: App {
    @StateObject private var game: GameModel
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif

    init() {
        // The Chicago font must be registered before any view asks for it.
        Retro.registerFonts()
        _game = StateObject(wrappedValue: GameModel())
    }

    var body: some Scene {
        WindowGroup("Chess Tutor") {
            ContentView()
                .environmentObject(game)
                #if os(macOS)
                .frame(minWidth: 940, minHeight: 680)
                #endif
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .commands { GameCommands(game: game) }
        #endif
    }
}

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched with `swift run` (no app bundle) so the window comes to the front.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct GameCommands: Commands {
    @ObservedObject var game: GameModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Game") { game.newGame() }
                .keyboardShortcut("n")
        }
        CommandGroup(replacing: .saveItem) {
            Toggle("Sound", isOn: $game.soundOn)
                .keyboardShortcut("s")
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Take Back Move") { game.undo() }
                .keyboardShortcut("z")
                .disabled(!game.canUndo)
        }
        CommandMenu("Tutor") {
            Button("Show Hint") { game.requestHint() }
                .keyboardShortcut("h", modifiers: [.command, .option])
                .disabled(!game.canHint)
            Button("Glossary\u{2026}") { game.openGlossary() }
                .keyboardShortcut("g", modifiers: [.command, .option])
            Button("Chess Rules\u{2026}") { game.openRules() }
                .keyboardShortcut("r", modifiers: [.command, .option])
            Button("Opening Lessons\u{2026}") { game.openOpenings() }
                .keyboardShortcut("l", modifiers: [.command, .option])
        }
        CommandMenu("Level") {
            Button("Easier") { game.easier() }
                .keyboardShortcut("-")
                .disabled(game.level <= Difficulty.minLevel)
            Button("Harder") { game.harder() }
                .keyboardShortcut("=")
                .disabled(game.level >= Difficulty.maxLevel)
        }
    }
}
#endif
#endif
