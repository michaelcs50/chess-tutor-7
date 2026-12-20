#if canImport(SwiftUI)
import SwiftUI
import ChessCore

struct PendingPromotion: Identifiable {
    let id = UUID()
    let from: Int
    let to: Int
}

/// Game state, turn flow, the computer opponent, the tutor, opening lessons, and difficulty progression.
@MainActor
final class GameModel: ObservableObject {
    // Board
    @Published private(set) var position = Position.standard
    @Published private(set) var sanHistory: [String] = []
    @Published private(set) var selected: Int?
    /// Destination square -> move, for the selected piece.
    @Published private(set) var targets: [Int: Move] = [:]
    @Published private(set) var lastMove: Move?

    // Tutor
    @Published private(set) var hintMove: Move?
    @Published private(set) var hintNote: TutorNote?
    @Published var hintRevealed = false
    @Published private(set) var feedbackNote: TutorNote?
    @Published private(set) var computerNote: TutorNote?
    @Published private(set) var openingNote: TutorNote?
    @Published private(set) var pieceNote: TutorNote?
    @Published private(set) var infoNote: TutorNote?

    // Openings
    /// The opening lesson being practiced, if any.
    @Published private(set) var practice: Opening?
    /// Name of the opening the game is in, e.g. "Italian Game".
    @Published private(set) var openingName: String?

    // Flow
    @Published private(set) var isThinking = false
    @Published private(set) var isAnalyzing = false
    @Published private(set) var isOver = false
    @Published var alert: RetroAlertModel?
    @Published var pendingPromotion: PendingPromotion?

    // Windows
    @Published var activeWindow: WindowID = .tutor
    @Published var showRules = false
    @Published var showGlossary = false
    @Published var showOpenings = false
    @Published var tutorZoomed = false
    @Published private(set) var glossaryRequest: ScrollRequest?
    @Published private(set) var highlightedTerm: String?

    // Settings & progress (persisted)
    @Published private(set) var level: Int
    @Published private(set) var playerColor: PieceColor
    @Published var autoHints: Bool {
        didSet {
            defaults.set(autoHints, forKey: Keys.autoHints)
            if autoHints { hintRevealed = true }
        }
    }
    @Published private(set) var wins: Int
    @Published private(set) var losses: Int
    @Published private(set) var draws: Int

    private enum Keys {
        static let level = "level", autoHints = "autoHints", playerColor = "playerColor"
        static let wins = "wins", losses = "losses", draws = "draws"
    }

    private enum Outcome {
        case win(String), loss(String), draw(String)
    }

    private let defaults = UserDefaults.standard
    private var history: [Position] = []
    private var repetitionKeys: [String] = []
    private var analysis: Analysis?
    private var analysisPosition: Position?
    /// A move the player made before the tutor finished analysing; graded once analysis arrives.
    private var pendingFeedback: (move: Move, before: Position)?
    /// Book moves that were available when the player's turn began.
    private var bookMovesAtTurnStart: [String] = []
    /// Bumped on new game / take back so stale background work is ignored.
    private var generation = 0

    init() {
        let d = UserDefaults.standard
        level = Difficulty.clamp(d.object(forKey: Keys.level) as? Int ?? 1)
        playerColor = PieceColor(rawValue: d.integer(forKey: Keys.playerColor)) ?? .white
        autoHints = d.object(forKey: Keys.autoHints) as? Bool ?? true
        wins = d.integer(forKey: Keys.wins)
        losses = d.integer(forKey: Keys.losses)
        draws = d.integer(forKey: Keys.draws)
        newGame()
    }

    // MARK: Derived state

    var gamesCompleted: Int { wins + losses + draws }
    var levelName: String { Difficulty.name(level) }
    var isPlayersTurn: Bool { !isOver && !isThinking && position.sideToMove == playerColor }
    var canUndo: Bool { history.count >= (playerColor == .white ? 1 : 2) }
    var canHint: Bool { isPlayersTurn && !(hintRevealed && hintNote != nil) }
    var showsHintOnBoard: Bool { hintRevealed && isPlayersTurn }

    var checkedKingSquare: Int? {
        position.inCheck ? position.kingSquare(position.sideToMove) : nil
    }

    var statusText: String {
        if isOver { return "Game over \u{2014} choose New Game to play again." }
        if isThinking { return "The computer is thinking\u{2026}" }
        if position.inCheck { return "Check! Your king is under attack." }
        return "Your move (\(playerColor.name))."
    }

    /// Notes shown in the tutor dialog, in reading order.
    var visibleNotes: [TutorNote] {
        var notes: [TutorNote] = []
        if let infoNote { notes.append(infoNote) }
        if let feedbackNote { notes.append(feedbackNote) }
        if let computerNote { notes.append(computerNote) }
        if let openingNote { notes.append(openingNote) }
        if let pieceNote { notes.append(pieceNote) }
        if hintRevealed, isPlayersTurn, let hintNote { notes.append(hintNote) }
        return notes
    }

    var movePairs: [(number: Int, white: String, black: String?)] {
        stride(from: 0, to: sanHistory.count, by: 2).map { i in
            (i / 2 + 1, sanHistory[i], i + 1 < sanHistory.count ? sanHistory[i + 1] : nil)
        }
    }

    /// Pieces `color` has captured so far.
    func captured(by color: PieceColor) -> [Piece] {
        let start: [PieceKind: Int] = [.pawn: 8, .knight: 2, .bishop: 2, .rook: 2, .queen: 1]
        let victims = color.opposite
        var out: [Piece] = []
        for kind in [PieceKind.queen, .rook, .bishop, .knight, .pawn] {
            let remaining = position.board.filter { $0 == Piece(kind, victims) }.count
            let missing = max(0, (start[kind] ?? 0) - remaining)
            out += Array(repeating: Piece(kind, victims), count: missing)
        }
        return out
    }

    private static func clean(_ san: String) -> String {
        san.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "#", with: "")
    }

    private var cleanHistory: [String] { sanHistory.map(GameModel.clean) }

    /// Still following the main line of the lesson being practiced?
    var practiceOnLine: Bool {
        guard let p = practice else { return false }
        let h = cleanHistory
        return h.count <= p.moves.count && Array(p.moves.prefix(h.count)) == h
    }

    private var practiceNextMove: String? {
        guard let p = practice, practiceOnLine, sanHistory.count < p.moves.count else { return nil }
        return p.moves[sanHistory.count]
    }

    // MARK: Windows

    func activate(_ window: WindowID) {
        if activeWindow != window { activeWindow = window }
    }

    func openGlossary(termID: String? = nil) {
        showGlossary = true
        activeWindow = .glossary
        if let termID {
            highlightedTerm = termID
            glossaryRequest = ScrollRequest(id: termID)
        }
    }

    func openOpenings() {
        showOpenings = true
        activeWindow = .openings
    }

    func openRules() {
        showRules = true
        activeWindow = .rules
    }

    func close(_ window: WindowID) {
        switch window {
        case .glossary: showGlossary = false; highlightedTerm = nil
        case .openings: showOpenings = false
        case .rules: showRules = false
        default: break
        }
        if activeWindow == window { activeWindow = .tutor }
    }

    // MARK: Game control

    func newGame(as color: PieceColor? = nil, practicing lesson: Opening? = nil) {
        generation += 1
        if let color {
            playerColor = color
            defaults.set(color.rawValue, forKey: Keys.playerColor)
        }
        practice = lesson
        position = .standard
        history = []
        repetitionKeys = [position.repetitionKey]
        sanHistory = []
        clearSelection()
        lastMove = nil
        hintMove = nil
        hintNote = nil
        feedbackNote = nil
        computerNote = nil
        openingNote = nil
        openingName = nil
        isThinking = false
        isAnalyzing = false
        isOver = false
        pendingPromotion = nil
        pendingFeedback = nil

        if let lesson {
            infoNote = TutorNote(
                kind: .opening, tone: .info, title: "Opening Lesson",
                headline: "Lesson: the \(lesson.name). You play \(playerColor.name).",
                reasons: [lesson.summary] + lesson.keyIdeas + [
                    "Follow the hints: each move of the main line is outlined on the board and explained. The computer will answer with the book replies.",
                ],
                footer: "Main line: " + lesson.lineText
            )
        } else {
            infoNote = TutorNote(
                kind: .welcome, tone: .info, title: "Welcome",
                headline: "New game! You play \(playerColor.name) against Level \(level): \(levelName).",
                reasons: [
                    Difficulty.blurb(level),
                    "Click one of your pieces to learn how it moves \u{2014} its legal squares are marked with dots.",
                    autoHints
                        ? "Hints appear automatically. The suggested move has a marching-ants outline, and the tutor explains the rule and the reason behind it. In the opening, hints follow opening theory and name the opening you're playing."
                        : "Click Hint whenever you'd like a suggestion and an explanation.",
                    "Underlined words are chess terms: click one to look it up in the Glossary.",
                    "New to openings? Choose a lesson from the Lessons menu to practice one move by move.",
                    "The computer gets a little stronger after each game you finish. You can always make it easier from the Level menu.",
                ]
            )
        }

        if position.sideToMove == playerColor {
            startPlayerTurn()
        } else {
            startComputerTurn()
        }
    }

    func startLesson(_ lesson: Opening) {
        close(.openings)
        newGame(as: lesson.side, practicing: lesson)
    }

    func setLevel(_ newLevel: Int, announce: Bool = true) {
        let l = Difficulty.clamp(newLevel)
        level = l
        defaults.set(l, forKey: Keys.level)
        if announce {
            infoNote = TutorNote(kind: .welcome, tone: .info, title: "Difficulty",
                                 headline: "The computer now plays at Level \(l): \(Difficulty.name(l)).",
                                 reasons: [Difficulty.blurb(l), "The change takes effect with the computer's next move."])
        }
    }

    func easier() { setLevel(level - 1) }
    func harder() { setLevel(level + 1) }

    func confirmResign() {
        guard !isOver else { return }
        alert = RetroAlertModel(
            icon: Icons.caution, title: "Resign this game?",
            message: "Resigning counts as a completed game, so the computer will get a little stronger. You can always lower the level afterward.",
            buttons: [
                RetroAlertButton(label: "Cancel", isDefault: true),
                RetroAlertButton(label: "Resign") { [weak self] in self?.finish(.loss("resignation")) },
            ]
        )
    }

    func showAbout() {
        alert = RetroAlertModel(
            icon: Icons.knight, title: "About Chess Tutor",
            message: "A friendly chess teacher for the classic desktop.\n\nGames completed: \(gamesCompleted)  (won \(wins), lost \(losses), drawn \(draws))\nCurrent level: \(level) \u{2014} \(levelName)\n\nChicago-style type: ChicagoFLF by Robin Casady (public domain).",
            buttons: [RetroAlertButton(label: "OK", isDefault: true)]
        )
    }

    // MARK: Player input

    func tap(_ sq: Int) {
        activate(.board)
        guard isPlayersTurn, pendingPromotion == nil else { return }
        if let from = selected, let move = targets[sq] {
            if move.promotion != nil {
                pendingPromotion = PendingPromotion(from: from, to: sq)
            } else {
                playerMove(move)
            }
            return
        }
        if let p = position[sq], p.color == playerColor, selected != sq {
            selected = sq
            var t: [Int: Move] = [:]
            for m in position.legalMoves(from: sq) where m.promotion == nil || m.promotion == .queen {
                t[m.to] = m
            }
            targets = t
            pieceNote = Tutor.pieceIntro(at: sq, in: position)
        } else {
            clearSelection()
        }
    }

    func promote(to kind: PieceKind) {
        guard let p = pendingPromotion else { return }
        pendingPromotion = nil
        playerMove(Move(from: p.from, to: p.to, promotion: kind))
    }

    func cancelPromotion() {
        pendingPromotion = nil
        clearSelection()
    }

    func requestHint() {
        guard isPlayersTurn else { return }
        hintRevealed = true
        if hintNote == nil && !isAnalyzing { startPlayerTurn() }
    }

    func undo() {
        guard canUndo else { return }
        generation += 1
        isThinking = false
        isAnalyzing = false
        isOver = false
        pendingFeedback = nil
        repeat {
            popPly()
        } while !history.isEmpty && position.sideToMove != playerColor
        clearSelection()
        feedbackNote = nil
        computerNote = nil
        openingNote = nil
        openingName = OpeningBook.name(for: sanHistory)?.name
        infoNote = TutorNote(kind: .welcome, tone: .info, title: "Take Back",
                             headline: "Move taken back \u{2014} try again!",
                             reasons: ["Taking moves back is a great way to learn. Look at what went wrong, then see what the tutor suggests."])
        if position.sideToMove == playerColor { startPlayerTurn() } else { startComputerTurn() }
    }

    // MARK: Turn flow

    private func playerMove(_ m: Move) {
        let before = position
        let historyBefore = cleanHistory
        let san = GameModel.clean(before.san(m))
        infoNote = nil
        computerNote = nil
        openingNote = nil
        pieceNote = nil
        hintNote = nil
        hintMove = nil

        var lessonEnded: String?
        if let lesson = practice, practiceOnLine, historyBefore.count < lesson.moves.count {
            let expected = lesson.moves[historyBefore.count]
            let why = OpeningBook.why(after: historyBefore, next: expected) ?? ""
            if san == expected {
                feedbackNote = TutorNote(kind: .feedback, tone: .good, title: "Your Move",
                                         headline: "Book move! \(before.san(m)) is the main line of the \(lesson.name).",
                                         reasons: [why])
            } else {
                feedbackNote = gradedFeedback(m, before: before)
                feedbackNote?.warnings.insert("You left the \(lesson.name) main line. The book move was \(expected): \(Tutor.lowercasedFirst(why))", at: 0)
                lessonEnded = lesson.name
                practice = nil
            }
        } else if bookMovesAtTurnStart.contains(san), let why = OpeningBook.why(after: historyBefore, next: san) {
            feedbackNote = TutorNote(kind: .feedback, tone: .good, title: "Your Move",
                                     headline: "Book move: \(before.san(m)). That's standard opening theory.",
                                     reasons: [why])
        } else {
            feedbackNote = gradedFeedback(m, before: before)
        }

        apply(m)
        if let name = lessonEnded {
            infoNote = TutorNote(kind: .opening, tone: .caution, title: "Lesson Ended",
                                 headline: "You've left the \(name). Keep playing on your own!",
                                 reasons: ["You can restart the lesson any time from the Lessons menu, or press Take Back to return to the main line."])
        }
        if checkGameOver() { return }
        startComputerTurn()
    }

    /// Engine-graded feedback, or a placeholder that is filled in when the analysis arrives.
    private func gradedFeedback(_ m: Move, before: Position) -> TutorNote {
        if let analysis, analysisPosition == before {
            return Tutor.feedback(for: m, in: before, analysis: analysis)
        }
        pendingFeedback = (m, before)
        return TutorNote(kind: .feedback, tone: .info, title: "Your Move",
                         headline: "You played \(before.san(m)). The tutor is checking it\u{2026}")
    }

    private func apply(_ m: Move) {
        sanHistory.append(position.san(m))
        history.append(position)
        position = position.making(m)
        repetitionKeys.append(position.repetitionKey)
        lastMove = m
        clearSelection()
        updateOpening()
    }

    /// Names the opening when the game reaches one, and wraps up a finished lesson.
    private func updateOpening() {
        if let o = OpeningBook.newlyNamed(cleanHistory) {
            openingName = o.name
            openingNote = Tutor.openingIntro(o, playerColor: playerColor)
        } else if sanHistory.count <= 24, let o = OpeningBook.name(for: cleanHistory) {
            openingName = o.name
        }
        if let lesson = practice, practiceOnLine, sanHistory.count >= lesson.moves.count {
            practice = nil
            infoNote = TutorNote(kind: .opening, tone: .good, title: "Lesson Complete",
                                 headline: "Well done! You played the whole main line of the \(lesson.name).",
                                 reasons: ["Remember the key ideas:"] + lesson.keyIdeas + ["Now the middlegame begins \u{2014} play on against the computer, or pick another lesson."])
        }
    }

    private func popPly() {
        guard let previous = history.popLast() else { return }
        position = previous
        repetitionKeys.removeLast()
        sanHistory.removeLast()
        lastMove = nil
    }

    private func clearSelection() {
        selected = nil
        targets = [:]
        pieceNote = nil
    }

    private func startComputerTurn() {
        isThinking = true
        let gen = generation
        let pos = position
        let historyBefore = cleanHistory
        let settings = Difficulty.settings(level)

        // In the opening the computer plays from the book (always, during a lesson).
        var bookSan: String? = practiceNextMove
        if bookSan == nil, practice == nil, historyBefore.count < 20 {
            bookSan = OpeningBook.continuations(after: historyBefore).randomElement()
        }

        Task.detached(priority: .userInitiated) { [weak self] in
            let start = Date()
            var move: Move?
            var fromBook = false
            if let san = bookSan, let m = pos.move(fromText: san) {
                move = m
                fromBook = true
            } else {
                move = Engine().chooseMove(pos, settings: settings).move
            }
            // A short pause so the move doesn't appear instantly.
            let elapsed = Date().timeIntervalSince(start)
            if elapsed < 0.7 {
                try? await Task.sleep(nanoseconds: UInt64((0.7 - elapsed) * 1_000_000_000))
            }
            await self?.computerFinished(move, fromBook: fromBook, historyBefore: historyBefore, gen: gen)
        }
    }

    private func computerFinished(_ move: Move?, fromBook: Bool, historyBefore: [String], gen: Int) {
        guard gen == generation else { return }
        isThinking = false
        guard let move else {
            _ = checkGameOver()
            return
        }
        let before = position
        let san = GameModel.clean(before.san(move))
        var note = Tutor.computerMove(move, in: before)
        if fromBook, let why = OpeningBook.why(after: historyBefore, next: san) {
            note.title = "Computer's Move \u{00B7} Book"
            note.reasons.insert(why, at: 0)
        }
        apply(move)
        computerNote = note
        if checkGameOver() { return }
        startPlayerTurn()
    }

    private func startPlayerTurn() {
        analysis = nil
        analysisPosition = nil
        hintMove = nil
        hintNote = nil
        hintRevealed = autoHints || practice != nil
        isAnalyzing = true
        let gen = generation
        let pos = position
        let historyNow = cleanHistory
        let lessonMove = practiceNextMove
        let book = OpeningBook.continuations(after: historyNow)
        bookMovesAtTurnStart = book
        let preferred = lessonMove ?? book.first
        let practicing = lessonMove != nil

        Task.detached(priority: .userInitiated) { [weak self] in
            let a = Engine().analyze(pos, settings: .tutor)
            var hint = a.bestMove
            var note: TutorNote?
            // Prefer the book move when it's sound (and always during a lesson).
            if let san = preferred, let m = pos.move(fromText: san),
               let why = OpeningBook.why(after: historyNow, next: san) {
                let score = a.moveScores[m] ?? Int.min
                if practicing || score >= a.score - 100 {
                    hint = m
                    let name = OpeningBook.name(for: historyNow + [san])?.name
                    note = Tutor.openingHint(for: m, in: pos, analysis: a, why: why, openingName: name, practicing: practicing)
                }
            }
            if note == nil, let best = a.bestMove {
                note = Tutor.hint(for: best, in: pos, analysis: a)
            }
            await self?.analysisFinished(a, hint: hint, note: note, for: pos, gen: gen)
        }
    }

    private func analysisFinished(_ a: Analysis, hint: Move?, note: TutorNote?, for pos: Position, gen: Int) {
        guard gen == generation else { return }
        isAnalyzing = false
        if pos == position {
            analysis = a
            analysisPosition = pos
            hintMove = hint
            hintNote = note
        } else if let pending = pendingFeedback, pending.before == pos {
            pendingFeedback = nil
            var graded = Tutor.feedback(for: pending.move, in: pos, analysis: a)
            if let existing = feedbackNote { graded.warnings = existing.warnings + graded.warnings }
            feedbackNote = graded
        }
    }

    // MARK: Game end & difficulty ramp

    private func checkGameOver() -> Bool {
        var outcome: Outcome?
        if position.legalMoves().isEmpty {
            if position.inCheck {
                outcome = position.sideToMove == playerColor ? .loss("checkmate") : .win("checkmate")
            } else {
                outcome = .draw("stalemate")
            }
        } else if position.halfmoveClock >= 100 {
            outcome = .draw("the 50-move rule")
        } else if let last = repetitionKeys.last, repetitionKeys.filter({ $0 == last }).count >= 3 {
            outcome = .draw("threefold repetition")
        } else if position.hasInsufficientMaterial {
            outcome = .draw("insufficient material")
        }
        guard let outcome else { return false }
        finish(outcome)
        return true
    }

    private func finish(_ outcome: Outcome) {
        generation += 1
        isOver = true
        isThinking = false
        isAnalyzing = false
        practice = nil
        hintNote = nil
        hintMove = nil
        clearSelection()

        let title: String
        let message: String
        let icon: [String]
        switch outcome {
        case .win(let how):
            wins += 1
            defaults.set(wins, forKey: Keys.wins)
            title = "You won by \(how)!"
            message = "Congratulations \u{2014} you beat the computer at Level \(level) (\(levelName))."
            icon = Icons.good
        case .loss(let how):
            losses += 1
            defaults.set(losses, forKey: Keys.losses)
            title = how == "resignation" ? "You resigned." : "Checkmate \u{2014} the computer wins."
            message = "Every loss teaches something. Use Take Back to return to the critical moment and see what the tutor suggests."
            icon = Icons.note
        case .draw(let why):
            draws += 1
            defaults.set(draws, forKey: Keys.draws)
            title = "Draw by \(why)."
            switch why {
            case "stalemate":
                message = "The side to move had no legal moves but was not in check, so the game is a draw. When you're winning, always leave the enemy king a square to move to!"
            case "threefold repetition":
                message = "The same position appeared three times, so the game is drawn."
            case "the 50-move rule":
                message = "Fifty moves passed with no capture or pawn move, so the game is drawn."
            default:
                message = "Neither side has enough pieces left to deliver checkmate."
            }
            icon = Icons.note
        }

        // Ramp up difficulty after every completed game (the player can opt to stay).
        let oldLevel = level
        let newLevel = Difficulty.clamp(level + 1)
        setLevel(newLevel, announce: false)
        let levelLine = newLevel > oldLevel
            ? "Game complete! The computer will now play at Level \(newLevel) (\(Difficulty.name(newLevel)))."
            : "You're at the highest level: \(Difficulty.name(newLevel))."

        infoNote = TutorNote(kind: .gameOver, tone: icon == Icons.good ? .good : .info,
                             title: "Game Over", headline: title, reasons: [message, levelLine])

        var buttons = [RetroAlertButton(label: "Review Board")]
        if newLevel > oldLevel {
            buttons.append(RetroAlertButton(label: "Stay at Level \(oldLevel)") { [weak self] in
                self?.setLevel(oldLevel, announce: false)
                self?.newGame()
            })
        }
        buttons.append(RetroAlertButton(label: "Next Game", isDefault: true) { [weak self] in self?.newGame() })
        alert = RetroAlertModel(icon: icon, title: title, message: message + "\n\n" + levelLine, buttons: buttons)
    }
}
#endif
