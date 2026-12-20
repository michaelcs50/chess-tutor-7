# Chess Tutor

A SwiftUI chess app that teaches you to play. Every move comes with a dialog box that explains
**the rule** behind the move and **why** a player would make it in the current position. It
also teaches **named openings** move by move.

The interface recreates the **System 7** Macintosh desktop:
- Chicago type throughout, using the bundled public-domain *ChicagoFLF*.
- A white menu bar with pull-down menus that highlight in inverse, dotted separators, an app menu, and a Balloon Help menu.
- Windows with pinstriped title bars on the active window, close and zoom boxes, and 1-pixel drop shadows.
- Windows you can drag; a dotted outline follows the mouse.
- System 7 scroll bars (arrow boxes, gray track, white thumb) and grow boxes.
- Double-bordered modal dialogs, 1-bit pixel-art pieces and icons, a dithered gray desktop, and marching ants.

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
| Your turn | **Hint**: the suggested move (outlined on the board with marching ants), the rule for that piece or special move, and the reasons: captures, trades, forks, pins, threats, checks, mate threats, escaping or defending attacked pieces, development, center control, castling, open files, passed pawns, and so on. Also an evaluation, e.g. "You have a slight edge. Material: you 39, computer 37." |
| In the opening | Hints follow **opening theory**: the book move, why it's played, and the name of the opening ("This is the Italian Game"). When the game reaches a named opening, the tutor introduces it with its plan and key ideas. |
| You click a piece | How that piece moves, how many legal moves it has (dots, or rings for captures), and why it can't move if it's pinned or blocked. |
| After your move | "Book move!" for opening theory. Otherwise a grade (Excellent / Good / Inaccuracy / Mistake / Blunder) against the tutor's analysis, what was better and why, and warnings about pieces left hanging or a mate allowed. |
| After the computer moves | Explains its move the same way and warns you about threats: check, attacked pieces, mate threats. |

**Glossary.** Chess terms in the tutor's text (fork, pin, tempo, fianchetto, passed pawn, ...)
have a dotted underline. Click one to open the **Glossary** window at that entry. The Glossary
can also be opened from the menus. It has about 40 terms.

**Opening lessons** (Lessons menu, or the Opening Lessons window). Pick an opening and the tutor
plays through its main line with you, explaining every move. The computer answers with the book
replies, a wrong move ends the lesson (Take Back to retry), and finishing the line recaps the
key ideas.
- **As White:** Italian Game (Giuoco Piano), Ruy Lopez, Scotch Game, Four Knights Game,
  Queen's Gambit, London System.
- **As Black:** Two Knights Defense, Petrov's Defense, Sicilian Defense, French Defense,
  Caro-Kann, Scandinavian, Queen's Gambit Declined and Accepted, Slav Defense, King's Indian Defense.

Even outside lessons, the computer plays book moves in the opening (picked at random, so you
meet different openings). The status bar always shows which opening you're in.

Turn **Show hints automatically** off to get hints only when you press **Hint**.
**Take Back** undoes your last move so you can try the tutor's idea.

## Difficulty

There are 10 levels, from *Beginner* (looks one move ahead and makes careless moves) to
*Champion* (searches 6 plies at full strength). **After every completed game the level goes up by one.**
The game-over dialog offers **Stay at Level N** to undo the increase. You can also lower the
level at any time with **Easier** in the tutor window, the **Level** menu, or ⌘-.
The level, the "automatic hints" setting and your win/loss/draw record are saved between launches.

The tutor's own analysis always runs at a fixed, solid strength, whatever the opponent's level.

## Project layout

```
Sources/ChessCore/        pure Swift, no UI. Unit-tested on macOS and Linux.
  Types.swift             pieces, squares, moves
  Position.swift          full rules, SAN, FEN, static exchange evaluation, hanging pieces
  Engine.swift            alpha-beta + quiescence search, piece-square-table evaluation
  Difficulty.swift        the 10 levels
  Tutor.swift             rule text, move explanations, feedback, opening hints, rule book
  Openings.swift          opening book: named lines, lessons, and a "why" for every book move
  Glossary.swift          chess terms and the term-linking used in the tutor's text
Sources/ChessTutor/       SwiftUI app
  Retro.swift             fonts (registers ChicagoFLF), dither patterns, icons, buttons,
                          checkbox, glossary-linked text, modal dialogs, marching ants
  RetroWindow.swift       System 7 windows: title bars, close/zoom boxes, dragging
  RetroScrollView.swift   System 7 scroll bars
  RetroMenus.swift        menu bar and pull-down menus
  PixelPieces.swift       16x16 1-bit chess piece sprites
  BoardView.swift         the board, highlights, status bar
  TutorPanel.swift        the tutor dialog box and move list
  ReferenceWindows.swift  Glossary, Opening Lessons and Chess Rules windows
  ContentView.swift       desktop, menus, window layout, promotion dialog
  GameModel.swift         turn flow, AI, analysis, lessons, difficulty ramp
  ChessTutorApp.swift     app entry and macOS keyboard commands
  Resources/ChicagoFLF.ttf
Tests/ChessCoreTests/     perft move generation, tactics, tutor text, openings, glossary
```

## Font

The app bundles **ChicagoFLF**, Robin Casady's public-domain recreation of the classic Chicago
system font (see `FONT-LICENSE-ChicagoFLF.txt`). Apple's own Chicago font isn't freely
redistributable. The font is registered at launch. If it's missing, the app falls back to Geneva
and then the system font. Monaco is used for the move list.
