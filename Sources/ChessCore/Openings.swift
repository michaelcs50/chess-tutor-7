import Foundation

/// A named chess opening: a main line of moves with an explanation for every move.
public struct Opening: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    /// The side a student plays when practicing this opening.
    public let side: PieceColor
    /// Main line in standard algebraic notation (no check symbols).
    public let moves: [String]
    /// How many plies of `moves` it takes to reach this opening's name.
    public let definingPly: Int
    /// Shown in the Openings window and practice lessons.
    public let isLesson: Bool
    public let summary: String
    public let keyIdeas: [String]

    init(_ name: String, side: PieceColor, line: String, definingPly: Int? = nil, lesson: Bool = false,
         summary: String = "", ideas: [String] = []) {
        self.name = name
        self.side = side
        self.moves = line.split(separator: " ").map(String.init)
        self.definingPly = definingPly ?? moves.count
        self.isLesson = lesson
        self.summary = summary
        self.keyIdeas = ideas
    }

    /// "1.e4 e5 2.Nf3 Nc6 3.Bc4"
    public var lineText: String { OpeningBook.formatLine(moves) }
}

/// A small opening book of basic, solid openings, used both to teach and to vary the computer's play.
public enum OpeningBook {
    public static func formatLine(_ moves: [String], startingPly: Int = 0) -> String {
        var out: [String] = []
        for (i, m) in moves.enumerated() {
            let ply = startingPly + i
            if ply % 2 == 0 {
                out.append("\(ply / 2 + 1).\(m)")
            } else if i == 0 {
                out.append("\(ply / 2 + 1)...\(m)")
            } else {
                out.append(m)
            }
        }
        return out.joined(separator: " ")
    }

    static func clean(_ san: String) -> String {
        san.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "#", with: "")
    }

    /// Openings whose main line starts with the moves played so far.
    public static func lines(following history: [String]) -> [Opening] {
        let h = history.map(clean)
        return openings.filter { $0.moves.count > h.count && Array($0.moves.prefix(h.count)) == h }
    }

    /// Book moves available after `history`, best-known first (lesson lines before others).
    public static func continuations(after history: [String]) -> [String] {
        var seen: [String] = []
        let candidates = lines(following: history).sorted { $0.isLesson && !$1.isLesson }
        for o in candidates {
            let next = o.moves[history.count]
            if !seen.contains(next) { seen.append(next) }
        }
        return seen
    }

    /// The most specific opening name reached by `history`.
    public static func name(for history: [String]) -> Opening? {
        let h = history.map(clean)
        return openings
            .filter { $0.definingPly <= h.count && $0.moves.count >= $0.definingPly
                && Array($0.moves.prefix($0.definingPly)) == Array(h.prefix($0.definingPly)) }
            .max { $0.definingPly < $1.definingPly }
    }

    /// The opening that `history` has *just* reached by name (its defining move was the last one played).
    public static func newlyNamed(_ history: [String]) -> Opening? {
        guard let o = name(for: history), o.definingPly == history.count else { return nil }
        return o
    }

    /// Why the book move `next` is played after `history`.
    public static func why(after history: [String], next: String) -> String? {
        notes[(history.map(clean) + [clean(next)]).joined(separator: " ")]
    }

    public static var lessons: [Opening] { openings.filter(\.isLesson) }

    // MARK: - The book

    public static let openings: [Opening] = [
        // Names for the first moves
        Opening("King's Pawn Opening", side: .white, line: "e4"),
        Opening("Queen's Pawn Opening", side: .white, line: "d4"),
        Opening("English Opening", side: .white, line: "c4"),
        Opening("R\u{E9}ti Opening", side: .white, line: "Nf3"),
        Opening("Open Game", side: .white, line: "e4 e5"),
        Opening("Closed Game", side: .white, line: "d4 d5"),
        Opening("King's Knight Opening", side: .white, line: "e4 e5 Nf3"),
        Opening("Italian Game", side: .white, line: "e4 e5 Nf3 Nc6 Bc4"),
        Opening("Philidor Defense", side: .black, line: "e4 e5 Nf3 d6"),
        Opening("King's Gambit", side: .white, line: "e4 e5 f4"),
        Opening("Vienna Game", side: .white, line: "e4 e5 Nc3"),
        Opening("Bishop's Opening", side: .white, line: "e4 e5 Bc4"),
        Opening("Pirc Defense", side: .black, line: "e4 d6"),
        Opening("Alekhine's Defense", side: .black, line: "e4 Nf6"),
        Opening("Indian Defense", side: .black, line: "d4 Nf6"),
        Opening("Dutch Defense", side: .black, line: "d4 f5"),

        // Lessons for White
        Opening("Italian Game: Giuoco Piano", side: .white,
                line: "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 O-O O-O", definingPly: 6, lesson: true,
                summary: "The \u{201C}quiet game.\u{201D} Both sides develop quickly, aim their bishops at the opponent's weakest square (f7 or f2) and castle. A perfect first opening.",
                ideas: ["Develop knights before bishops, and get every minor piece off the back rank.",
                        "The bishop on c4 targets f7, which only Black's king defends.",
                        "c3 and d3 build a solid pawn center; d4 can come later.",
                        "Castle early to keep the king safe."]),
        Opening("Ruy Lopez", side: .white,
                line: "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O", definingPly: 5, lesson: true,
                summary: "Also called the Spanish Game, one of the oldest and most respected openings. White's bishop pressures the knight that defends e5, building slow, lasting pressure.",
                ideas: ["Attack the defender: the c6 knight is the piece guarding e5.",
                        "Castle early; the e4 pawn is safe because the e-file would open toward Black's king.",
                        "Re1 and c3 prepare d4 to win the center.",
                        "The bishop retreats to b3, where it still eyes f7."]),
        Opening("Scotch Game", side: .white,
                line: "e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nc3 Bb4 Nxc6 bxc6 Bd3 d5 exd5 cxd5 O-O O-O", definingPly: 5, lesson: true,
                summary: "White opens the center at once with d4, so the pieces get active quickly. Direct and easy to understand.",
                ideas: ["Strike in the center before the opponent is fully developed.",
                        "A knight on d4 is powerful in the center.",
                        "Trade pieces when it helps you develop or defend.",
                        "Open positions reward fast development and castling."]),
        Opening("Four Knights Game", side: .white,
                line: "e4 e5 Nf3 Nc6 Nc3 Nf6 Bb5 Bb4 O-O O-O d3 d6", definingPly: 6, lesson: true,
                summary: "Both sides bring out their knights first: the most natural developing moves there are. Very solid and hard to go wrong in.",
                ideas: ["\u{201C}Knights before bishops\u{201D}: knights have fewer good squares, so place them first.",
                        "Each knight defends a center pawn and attacks one of the opponent's.",
                        "Symmetrical positions are balanced; whoever develops better gets the edge."]),
        Opening("Queen's Gambit", side: .white,
                line: "d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 Nbd7", definingPly: 3, lesson: true,
                summary: "White offers the c-pawn to pull Black's d5 pawn out of the center. It's not a real sacrifice: White can usually win the pawn back. A classic of world championship chess.",
                ideas: ["Attack the center with a wing pawn (c4) to lure away a center pawn.",
                        "Bg5 pins the f6 knight, which defends d5.",
                        "Steady development and castling come before any attack."]),
        Opening("London System", side: .white,
                line: "d4 d5 Bf4 Nf6 e3 e6 Nf3 Bd6 Bg3 O-O Bd3 c5 c3 Nc6 Nbd2", definingPly: 3, lesson: true,
                summary: "A system opening: White builds the same sturdy setup against almost anything. The bishop comes out to f4 before e3 locks it in.",
                ideas: ["Develop the dark-squared bishop before playing e3.",
                        "The pawn triangle c3\u{2013}d4\u{2013}e3 makes the center rock solid.",
                        "Simple plans: castle, then play for e4 or a kingside attack."]),

        // Lessons for Black
        Opening("Two Knights Defense", side: .black,
                line: "e4 e5 Nf3 Nc6 Bc4 Nf6 d3 Be7 O-O O-O Re1 d6", definingPly: 6, lesson: true,
                summary: "Against the Italian bishop, Black develops a second knight and counterattacks the e4 pawn instead of copying White.",
                ideas: ["Answer pressure with counter-pressure: ...Nf6 hits e4.",
                        "Develop, castle, and keep the e5 pawn protected.",
                        "Watch the f7 square: it is Black's weak point in the Italian."]),
        Opening("Petrov's Defense", side: .black,
                line: "e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4 d4 d5 Bd3 Bd6 O-O O-O", definingPly: 4, lesson: true,
                summary: "Black answers Nf3 by counterattacking e4. Famously solid, with one trap to know: kick the knight with ...d6 before taking back on e4.",
                ideas: ["Counterattack instead of defending.",
                        "Never copy blindly: after Nxe5, play ...d6 first, not ...Nxe4.",
                        "Symmetry plus solid development makes Black very hard to beat."]),
        Opening("Sicilian Defense", side: .black,
                line: "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2 e5 Nb3 Be7 O-O O-O", definingPly: 2, lesson: true,
                summary: "The most popular answer to 1.e4. Black fights for the d4 square from the side, aiming for an unbalanced game with winning chances.",
                ideas: ["Trade a wing pawn (c-pawn) for White's center pawn (d-pawn).",
                        "The half-open c-file becomes Black's highway for counterplay.",
                        "...a6 (the Najdorf) keeps White's pieces off b5."]),
        Opening("French Defense", side: .black,
                line: "e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 a3 c4", definingPly: 2, lesson: true,
                summary: "Black prepares ...d5 with a pawn ready to recapture. A solid, strategic defense built around attacking White's pawn chain at its base.",
                ideas: ["Attack a pawn chain at its base (d4), not its head (e5).",
                        "...c5, ...Nc6 and ...Qb6 all pile up on d4.",
                        "The light-squared bishop can get stuck behind the pawns, so be patient."]),
        Opening("Caro-Kann Defense", side: .black,
                line: "e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 Nf3 Nd7 h4 h6 h5 Bh7 Bd3 Bxd3 Qxd3 e6", definingPly: 2, lesson: true,
                summary: "Like the French, Black challenges e4 with ...d5, but first plays ...c6 so the light-squared bishop can come out. Rock solid.",
                ideas: ["Prepare ...d5 with ...c6 and keep the c8 bishop free.",
                        "Develop the bishop to f5 before playing ...e6.",
                        "A sound pawn structure makes for a comfortable endgame."]),
        Opening("Scandinavian Defense", side: .black,
                line: "e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6 Nf3 c6 Bc4 Bf5 Bd2 e6", definingPly: 2, lesson: true,
                summary: "Black challenges e4 on move one. The queen recaptures early, then steps to safety on a5. Simple to learn, with clear plans.",
                ideas: ["An early queen move can be fine if she finds a safe square quickly.",
                        "...c6 gives the queen a retreat and supports the center.",
                        "Develop the c8 bishop to f5 before ...e6."]),
        Opening("Queen's Gambit Declined", side: .black,
                line: "d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 Nbd7", definingPly: 4, lesson: true,
                summary: "Black politely declines the gambit pawn and keeps a strong pawn on d5. One of the most reliable defenses in chess.",
                ideas: ["Keep a firm grip on d5 with ...e6.",
                        "Break pins by placing a piece in between (...Be7).",
                        "Castle, then free the position with ...c5 or ...c6 and ...dxc4."]),
        Opening("Queen's Gambit Accepted", side: .black,
                line: "d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5 O-O a6", definingPly: 4, lesson: true,
                summary: "Black takes the gambit pawn but doesn't try to keep it, using the time White spends winning it back to develop and strike with ...c5.",
                ideas: ["Don't hang on to a gambit pawn at all costs; develop instead.",
                        "Strike back at the center with ...c5.",
                        "...a6 and ...b5 gain queenside space."]),
        Opening("Slav Defense", side: .black,
                line: "d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6 Bxc4 Bb4 O-O O-O", definingPly: 4, lesson: true,
                summary: "Black defends d5 with the c-pawn, keeping the light-squared bishop free to develop to f5. Solid, with active pieces.",
                ideas: ["Support d5 with ...c6 so the c8 bishop isn't blocked.",
                        "Get the bishop out before ...e6.",
                        "...Bb4 pins the c3 knight and adds pressure."]),
        Opening("King's Indian Defense", side: .black,
                line: "d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5 O-O Nc6", definingPly: 6, lesson: true,
                summary: "Black lets White build a big center, then attacks it. The bishop is fianchettoed on g7, where it sweeps the long diagonal.",
                ideas: ["Fianchetto: ...g6 and ...Bg7 put the bishop on the long diagonal.",
                        "Castle early, then strike the center with ...e5.",
                        "Let the opponent overextend, then counterattack."]),

        // More named variations (used for naming and book play)
        Opening("Sicilian Defense: Najdorf Variation", side: .black,
                line: "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2 e5 Nb3 Be7 O-O O-O", definingPly: 10),
        Opening("French Defense: Advance Variation", side: .black,
                line: "e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 a3 c4", definingPly: 5),
        Opening("French Defense: Classical Variation", side: .black,
                line: "e4 e6 d4 d5 Nc3 Nf6 Bg5 Be7 e5 Nfd7 Bxe7 Qxe7 f4 O-O Nf3 c5", definingPly: 6),
        Opening("Caro-Kann Defense: Classical Variation", side: .black,
                line: "e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 Nf3 Nd7 h4 h6 h5 Bh7 Bd3 Bxd3 Qxd3 e6", definingPly: 8),
    ]

    // MARK: - Why each book move is played (keyed by the moves so far, including the move)

    static let notes: [String: String] = {
        var n: [String: String] = [:]
        func add(_ line: String, _ explanations: [String]) {
            let moves = line.split(separator: " ").map(String.init)
            precondition(moves.count == explanations.count, "book notes mismatch: \(line)")
            for i in moves.indices where !explanations[i].isEmpty {
                n[moves[0...i].joined(separator: " ")] = explanations[i]
            }
        }

        let e4 = "Opens with the king's pawn. It grabs the center, controls d5 and f5, and opens diagonals for the queen and the light-squared bishop."
        let d4 = "Opens with the queen's pawn. It takes the center and, unlike e4, is already protected by the queen. d4 games tend to be slower and more strategic."
        let e5 = "Black mirrors White, claiming an equal share of the center and freeing the bishop and queen. This starts the Open Game."
        let nf3 = "Develops a knight toward the center with tempo: it attacks the e5 pawn, so Black has to defend it."
        let nc6 = "The most natural defense: the knight develops and protects e5 at the same time."
        let d5 = "Black stops White from building a full pawn center with e4, and stakes a claim in the center too."

        // Italian: Giuoco Piano
        add("e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 O-O O-O", [
            e4, e5, nf3, nc6,
            "The Italian bishop aims at f7, the weakest square near Black's king, since only the king protects it. It develops and gets White ready to castle.",
            "Black copies the idea: the bishop eyes f2, White's own weak point. This is the Giuoco Piano, Italian for \u{201C}quiet game.\u{201D}",
            "Prepares d4 to build a big pawn center, and keeps Black's knight off d4 and b4.",
            "Develops the last kingside minor piece and attacks the e4 pawn.",
            "Calmly protects e4. A solid, modern approach: build slowly and keep everything safe.",
            "Black supports e5 and opens the diagonal for the light-squared bishop.",
            "White castles: the king is tucked away safely and the rook comes closer to the center.",
            "Black castles too. Both sides have developed and have safe kings: a textbook opening.",
        ])
        // Two Knights
        add("e4 e5 Nf3 Nc6 Bc4 Nf6 d3 Be7 O-O O-O Re1 d6", [
            "", "", "", "", "",
            "The Two Knights Defense: instead of copying with ...Bc5, Black develops the other knight and counterattacks e4 right away.",
            "Defends e4 calmly. (The sharp alternative Ng5 attacks f7 and leads to wild tactics.)",
            "A modest but solid square for the bishop, clearing the way to castle.",
            "King safety first: White castles.",
            "Black castles too, and both kings are safe.",
            "The rook moves to the e-file to support e4 and the center.",
            "Black secures e5 and opens the c8 bishop's diagonal.",
        ])
        // Ruy Lopez
        add("e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O", [
            "", "", "", "",
            "The Ruy Lopez (Spanish Game): the bishop attacks the knight that defends e5, creating long-term pressure.",
            "The Morphy Defense: Black asks the bishop right away to retreat or trade.",
            "The bishop keeps up the pressure on the knight instead of trading it.",
            "Black develops and counterattacks e4.",
            "White castles. The e4 pawn looks loose, but taking it would open the e-file toward Black's king.",
            "Black develops and gets ready to castle. This is the main Closed Ruy Lopez.",
            "Protects e4 with the rook. Now Bxc6 followed by Nxe5 really threatens to win a pawn.",
            "Black chases the bishop away, gaining space on the queenside.",
            "The bishop retreats to a great diagonal, still aiming at f7.",
            "Black firmly protects e5 and opens the diagonal for the light-squared bishop.",
            "Prepares d4, and gives the bishop a retreat square on c2.",
            "Black castles. Both sides are developed, and a rich, balanced middlegame lies ahead.",
        ])
        // Scotch
        add("e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nc3 Bb4 Nxc6 bxc6 Bd3 d5 exd5 cxd5 O-O O-O", [
            "", "", "", "",
            "The Scotch Game: White strikes in the center at once, challenging e5 before Black is fully developed.",
            "Black takes. The e5 pawn couldn't be held anyway.",
            "White recaptures with the knight, which now stands strongly in the center.",
            "Develops with a threat against e4.",
            "Defends e4 and develops another piece.",
            "Pins the c3 knight, renewing the pressure on e4.",
            "Trades knights first, so the c6 knight can't bother White any more.",
            "Black recaptures toward the center.",
            "Develops and protects e4 once more, preparing to castle.",
            "Black challenges the center with a pawn.",
            "White trades pawns to open lines for the pieces.",
            "Black recaptures and keeps a strong central pawn.",
            "White castles to safety.",
            "Black castles too: equal and balanced.",
        ])
        // Four Knights
        add("e4 e5 Nf3 Nc6 Nc3 Nf6 Bb5 Bb4 O-O O-O d3 d6", [
            "", "", "", "",
            "Simple development: the knight protects e4. This heads for the Four Knights Game.",
            "Black develops a knight too. With four knights out, the opening is named.",
            "The Spanish idea: the bishop pressures the knight that defends e5.",
            "Black copies, pressuring White's c3 knight.",
            "White castles first.",
            "Both kings are now safe.",
            "Solidly protects e4 and opens the c1 bishop's diagonal.",
            "Black copies: e5 is protected and the c8 bishop can come out.",
        ])
        // Petrov
        add("e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4 d4 d5 Bd3 Bd6 O-O O-O", [
            "", "", "",
            "Petrov's Defense: instead of defending e5, Black counterattacks e4. Very solid, but beware a famous trap.",
            "White grabs the e5 pawn, at least for now.",
            "Important! Black kicks the knight first. Taking back at once with ...Nxe4? loses to Qe2, which pins the knight to the king.",
            "The knight retreats to its natural square.",
            "Now Black safely wins back the pawn, and material is level.",
            "White grabs the center and opens the bishop's diagonal.",
            "Black supports the centralized e4 knight with a pawn.",
            "Develops while attacking the strong knight on e4.",
            "Black develops, mirroring White.",
            "White castles.",
            "Black castles: a symmetrical, solid position.",
        ])
        // Queen's Gambit (Declined)
        add("d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 Nbd7", [
            d4, d5,
            "The Queen's Gambit: White offers the c-pawn to lure Black's d5 pawn away from the center. It's not a true gambit, since White can usually win the pawn back.",
            "The Queen's Gambit Declined: Black keeps the d5 pawn firmly supported. Very solid, though the c8 bishop is now hemmed in.",
            "Develops and adds pressure on d5.",
            "Black develops and defends d5 again.",
            "Pins the f6 knight to the queen, so it does less to defend d5.",
            "Black breaks the pin by putting the bishop in between.",
            "Opens the way for the light-squared bishop and supports d4.",
            "Black castles to safety.",
            "White develops the last knight toward the center.",
            "Black develops and gets ready for ...c5 or ...c6 to fight for the center.",
        ])
        // QGA
        add("d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5 O-O a6", [
            "", "", "",
            "The Queen's Gambit Accepted: Black takes the pawn, giving up the center for now and planning to develop quickly.",
            "White develops first. The c4 pawn can be won back later, and Black shouldn't try to keep it.",
            "Natural development.",
            "Opens the bishop's diagonal so it can recapture on c4.",
            "Black opens the diagonal for the f8 bishop.",
            "White wins back the pawn with a well-placed bishop.",
            "Black strikes at White's center pawn on d4.",
            "White castles.",
            "Prepares ...b5 to gain space and chase the bishop.",
        ])
        // Slav
        add("d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6 Bxc4 Bb4 O-O O-O", [
            "", "", "",
            "The Slav Defense: Black supports d5 with the c-pawn, which keeps the c8 bishop free (unlike ...e6).",
            "Develops and keeps an eye on e5.",
            "Develops and defends d5.",
            "Adds more pressure on d5.",
            "Now Black takes on c4, hoping to hold the pawn with ...b5.",
            "Stops ...b5, so Black can't hold on to the extra pawn.",
            "The point of the Slav: the bishop develops outside the pawn chain before ...e6.",
            "Prepares to recapture on c4.",
            "Now ...e6 is fine, because the bishop is already out.",
            "White wins back the pawn. Material is equal.",
            "Pins the c3 knight while developing.",
            "White castles.",
            "Black castles: solid and fully developed.",
        ])
        // London
        add("d4 d5 Bf4 Nf6 e3 e6 Nf3 Bd6 Bg3 O-O Bd3 c5 c3 Nc6 Nbd2", [
            "", "",
            "The London System: the bishop comes out before e3 locks it in. White aims for a sturdy setup that works against almost anything.",
            "Natural development.",
            "Supports d4 and opens the f1 bishop's diagonal.",
            "Black prepares to develop the dark-squared bishop.",
            "Develops and controls e5.",
            "Black challenges White's strong bishop.",
            "Keeps the bishop. If Black trades, the h-pawn recaptures and opens the h-file for White's rook.",
            "Black castles.",
            "The bishop aims at Black's castled king.",
            "Black strikes at d4.",
            "The classic London pawn triangle: d4 is now rock solid.",
            "Develops, adding pressure on d4.",
            "Develops the last minor piece; White is ready to castle. The London setup is complete.",
        ])
        // Sicilian Najdorf
        add("e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2 e5 Nb3 Be7 O-O O-O", [
            e4,
            "The Sicilian Defense: Black fights for d4 from the side, creating an unbalanced game. It's the most popular reply to e4.",
            "Develops and prepares d4.",
            "Controls e5 and opens the c8 bishop's diagonal.",
            "White opens the center.",
            "Black trades a side pawn for a center pawn, a key Sicilian idea.",
            "White recaptures with a strongly centralized knight.",
            "Develops with tempo by attacking e4.",
            "Defends e4.",
            "The Najdorf Variation: a flexible move that controls b5, so White's pieces can't use it.",
            "A calm developing move, preparing to castle.",
            "Kicks the strong d4 knight and claims central space.",
            "The knight retreats safely.",
            "Develops and prepares to castle.",
            "White castles.",
            "Black castles too.",
        ])
        // French Advance
        add("e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 a3 c4", [
            "",
            "The French Defense: Black prepares ...d5 with a pawn ready to recapture. Solid, but the c8 bishop can get stuck behind the pawns.",
            "White takes the full center.",
            "Black challenges e4 at once.",
            "The Advance Variation: White gains space and cramps Black's kingside.",
            "Black attacks d4, the base of White's pawn chain. This is the key French idea.",
            "Supports d4 with another pawn.",
            "Adds pressure on d4.",
            "Defends d4 again.",
            "The queen joins the attack on d4 and also eyes b2.",
            "Prepares b4 to gain space on the queenside.",
            "Black locks the queenside and stops b4. The position is now closed.",
        ])
        // French Classical
        add("e4 e6 d4 d5 Nc3 Nf6 Bg5 Be7 e5 Nfd7 Bxe7 Qxe7 f4 O-O Nf3 c5", [
            "", "", "", "",
            "Develops and defends e4.",
            "Attacks e4 a second time.",
            "Pins the f6 knight, so it can't take on e4.",
            "Black breaks the pin.",
            "Gains space and kicks the knight away.",
            "The knight retreats.",
            "Trades off Black's good bishop.",
            "Black recaptures with the queen.",
            "Supports e5 with another pawn.",
            "Black castles.",
            "Develops the knight.",
            "Black strikes at the pawn chain.",
        ])
        // Caro-Kann
        add("e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 Nf3 Nd7 h4 h6 h5 Bh7 Bd3 Bxd3 Qxd3 e6", [
            "",
            "The Caro-Kann Defense: like the French, Black prepares ...d5, but keeps the c8 bishop free. Famous for its solidity.",
            "White builds a classic pawn center.",
            "Black challenges e4.",
            "Defends e4 while developing.",
            "Black trades off White's center pawn.",
            "White recaptures with the knight.",
            "The point of the Caro-Kann: the bishop develops and gains tempo by attacking the knight.",
            "The knight steps away and attacks the bishop.",
            "The bishop retreats but stays on its good diagonal.",
            "Develops the knight.",
            "Develops, and stops White's knight from jumping to e5.",
            "Threatens h5, which would chase the bishop off its diagonal.",
            "Gives the bishop a safe retreat on h7.",
            "Gains space on the kingside.",
            "The bishop retreats.",
            "Offers to trade off Black's good bishop.",
            "Black accepts the trade.",
            "The queen recaptures and is now well placed.",
            "Black opens the f8 bishop's diagonal and solidifies the center.",
        ])
        // Scandinavian
        add("e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6 Nf3 c6 Bc4 Bf5 Bd2 e6", [
            "",
            "The Scandinavian Defense: Black challenges e4 on the very first move.",
            "White takes the pawn.",
            "Black recaptures with the queen, though she is now exposed in the center.",
            "Develops with tempo by attacking the queen.",
            "The queen steps aside to a safe square from which she still eyes the c3 knight.",
            "White takes the center.",
            "Black develops.",
            "White develops.",
            "Gives the queen a retreat square and supports the center.",
            "Develops the bishop actively.",
            "Black develops the bishop outside the pawn chain.",
            "Develops, and protects the c3 knight a second time.",
            "Solid: opens the f8 bishop's diagonal.",
        ])
        // King's Indian
        add("d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5 O-O Nc6", [
            d4,
            "An Indian Defense: Black controls e4 with a piece instead of a pawn, staying flexible.",
            "White grabs more central space.",
            "Prepares to fianchetto the bishop on g7.",
            "Develops and prepares e4.",
            "The fianchetto: the bishop on g7 eyes the center along the long diagonal. This is the King's Indian Defense.",
            "White builds a big pawn center.",
            "Black controls e5 and prepares ...e5.",
            "Develops the knight.",
            "Black castles.",
            "Develops and prepares to castle.",
            "Black strikes at the center: the main King's Indian plan.",
            "White castles.",
            "Adds pressure on d4.",
        ])
        // Short named lines
        add("e4 e5 f4", ["", "", "The King's Gambit: White offers a pawn to open the f-file and attack. Exciting, but risky."])
        add("e4 e5 Nc3", ["", "", "The Vienna Game: White protects e4 and keeps the option of f4 later."])
        add("e4 e5 Bc4", ["", "", "The Bishop's Opening: the bishop aims at f7 right away."])
        add("e4 e5 Nf3 d6", ["", "", "", "The Philidor Defense: solid but a little passive; it protects e5 with a pawn."])
        add("e4 d6", ["", "The Pirc Defense: Black lets White take the center, planning to attack it later."])
        add("e4 Nf6", ["", "Alekhine's Defense: the knight provokes White's pawns forward, hoping they become targets."])
        add("d4 f5", ["", "The Dutch Defense: Black grabs e4 with a pawn and plans a kingside attack."])
        add("c4", ["The English Opening: White controls d5 from the side and keeps the position flexible."])
        add("Nf3", ["The R\u{E9}ti Opening: White develops first and decides on a pawn structure later."])
        add("e4 e5 Nf3", ["", "", nf3])
        _ = (e5, nc6, d5)
        return n
    }()
}
