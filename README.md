# Chess Tutor

A SwiftUI chess app that teaches you to play. Every move comes with a dialog box that explains
**the rule** behind the move and **why** a player would make it in the current position. The look
is an early-90s Macintosh desktop: 1-bit black and white, dithered grays, pinstriped title bars,
square close boxes, hard drop shadows, double-bordered alert boxes and marching-ants selections.

## Running it

Requires Xcode 15+ (Swift 5.9), macOS 13+ (also iOS/iPadOS 16+).

**macOS, quickest:** open `Package.swift` in Xcode, pick the `ChessTutor` scheme and "My Mac", press Run.
Or from Terminal: `swift run -c release ChessTutor`.

**iOS / proper app bundle (optional):** `brew install xcodegen && xcodegen generate`, then open
`ChessTutor.xcodeproj` and run `ChessTutor-iOS` or `ChessTutor-macOS`.

**Engine tests** (they run on Linux too): `swift test`.

## How the tutoring works

| When | What the tutor box shows |
| --- | --- |
| Your turn | **Hint**: the suggested move (outlined on the board with marching ants), the rule for that piece or special move, and the reasons: captures, trades, forks, pins, threats, checks, mate threats, escaping or defending attacked pieces, development, center control, castling, open files, passed pawns, and so on. Also an evaluation ("You have a slight edge. Material: you 39, computer 37"). |
| You click a piece | How that piece moves, how many legal moves it has (dots, or rings for captures), and why it can't move if it's pinned or blocked. |
| After your move | Grades it (Excellent / Good / Inaccuracy / Mistake / Blunder) against the tutor's analysis, says what was better and why, and warns about pieces you left hanging or a mate you allowed. |
| After the computer moves | Explains its move the same way and warns you about threats: check, attacked pieces, mate threats. |

Turn **Show hints automatically** off to get hints only when you press **Hint**.
**Take Back** undoes your last move so you can try the tutor's idea. **Chess Rules…** opens a rule book.

## Difficulty

There are 10 levels, from *Beginner* (looks one move ahead and makes careless moves) to
*Champion* (searches 6 plies at full strength). **After every completed game the level goes up by one.**
The game-over dialog offers **Stay at Level N** to undo the increase. You can also lower the
level at any time with **Easier** in the tutor window, the **Level** menu, or ⌘-.
The level, the "automatic hints" setting and your win/loss/draw record are saved between launches.

The tutor's own analysis always runs at a fixed, solid strength, whatever the opponent's level.

## Project layout

```
Sources/ChessCore/      pure Swift, no UI. Unit-tested.
  Types.swift           pieces, squares, moves
  Position.swift        full rules: legal moves, check, castling, en passant, promotion,
                        SAN notation, FEN, static exchange evaluation, hanging pieces
  Engine.swift          alpha-beta + quiescence search, piece-square-table evaluation
  Difficulty.swift      the 10 levels (depth, randomness, blunder rate, time)
  Tutor.swift           rule text, move explanations, feedback grading, rule book
Sources/ChessTutor/     SwiftUI app
  Retro.swift           System 7-style kit: dither patterns, pixel icons, windows,
                        buttons, checkbox, modal alerts, marching ants, fonts
  BoardView.swift       1-bit board, glyph pieces, highlights
  TutorPanel.swift      the tutor dialog box and move list
  ContentView.swift     desktop, menu bar, layout, promotion dialog, rules window
  GameModel.swift       turn flow, background AI and analysis, difficulty ramp
  ChessTutorApp.swift   app entry and macOS menu commands
Tests/ChessCoreTests/   perft move-generation checks, tactics, tutor text, full-game smoke test
```

## Fonts

Titles use a Chicago-style font if one is installed (`ChicagoFLF`, `Chicago` or `Charcoal`). Otherwise
they use Geneva, and body text uses Geneva. Monaco is used for the move list. All of these fall back to
the system font on iOS. For the full 1991 look, add a freely licensed Chicago clone such as ChicagoFLF to the
app target and list it under `UIAppFonts` / `ATSApplicationFontsPath`.
