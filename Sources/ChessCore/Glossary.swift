import Foundation

public struct GlossaryEntry: Identifiable, Hashable, Sendable {
    /// URL-safe slug, e.g. "open-file".
    public let id: String
    public let term: String
    public let definition: String
    /// Words in tutor text that link to this entry (lowercase).
    let aliases: [String]
}

/// Chess terms the tutor uses. Terms in the tutor's sentences become clickable links to these.
public enum Glossary {
    public static let entries: [GlossaryEntry] = raw
        .map { GlossaryEntry(id: slug($0.0), term: $0.0, definition: $0.2, aliases: $0.1.map { $0.lowercased() }) }
        .sorted { $0.term.localizedCaseInsensitiveCompare($1.term) == .orderedAscending }

    public static func entry(id: String) -> GlossaryEntry? { entries.first { $0.id == id } }

    public struct Segment: Hashable, Sendable {
        public let text: String
        /// Glossary entry id if this piece of text is a linked term.
        public let termID: String?
    }

    /// Splits `text` into plain pieces and glossary terms. Only the first mention of each term is linked.
    public static func segments(in text: String) -> [Segment] {
        let ns = text as NSString
        var out: [Segment] = []
        var cursor = 0
        var linked = Set<String>()
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let word = ns.substring(with: match.range)
            guard let id = aliasToID[word.lowercased()], !linked.contains(id) else { continue }
            if match.range.location > cursor {
                out.append(Segment(text: ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)), termID: nil))
            }
            out.append(Segment(text: word, termID: id))
            linked.insert(id)
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length {
            out.append(Segment(text: ns.substring(from: cursor), termID: nil))
        }
        return out
    }

    // MARK: Internals

    static func slug(_ term: String) -> String {
        term.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
            .split(separator: "-").joined(separator: "-")
    }

    static let aliasToID: [String: String] = {
        var d: [String: String] = [:]
        for e in entries { for a in e.aliases { d[a] = e.id } }
        return d
    }()

    static let regex: NSRegularExpression = {
        let all = aliasToID.keys.sorted { $0.count > $1.count }.map(NSRegularExpression.escapedPattern(for:))
        return try! NSRegularExpression(pattern: "\\b(" + all.joined(separator: "|") + ")\\b", options: [.caseInsensitive])
    }()

    // (term, aliases, definition)
    static let raw: [(String, [String], String)] = [
        ("Algebraic notation", ["algebraic notation", "notation"],
         "The standard way to write moves. Files are a\u{2013}h, ranks 1\u{2013}8. Pieces are K, Q, R, B, N (pawns get no letter). \u{201C}x\u{201D} means a capture, \u{201C}+\u{201D} check, \u{201C}#\u{201D} checkmate, and O-O / O-O-O castling. Example: Nf3 means a knight moves to f3."),
        ("Back rank", ["back rank", "back-rank"],
         "A player's first rank, where the pieces start. A king stuck there behind its own pawns can be mated by a rook or queen: a \u{201C}back-rank mate.\u{201D}"),
        ("Blunder, mistake & inaccuracy", ["blunder", "mistake", "inaccuracy"],
         "Ways of grading a bad move. An inaccuracy is slightly worse than the best move, a mistake gives away a real advantage, and a blunder loses material or the game outright."),
        ("Book move", ["book move", "main line", "opening theory"],
         "A move from established opening theory, \u{201C}the book.\u{201D} The main line is the most respected sequence of book moves."),
        ("Castling", ["castling", "castle", "castles", "castled", "o-o"],
         "A special king move: the king goes two squares toward a rook, and the rook jumps to the other side of the king. It needs an unmoved king and rook, empty squares between them, and the king may not be in check, pass through check, or land in check."),
        ("Center", ["center", "centre", "central", "centralized"],
         "The four middle squares: d4, e4, d5 and e5. Pieces and pawns that control the center have more influence over the whole board."),
        ("Check", ["check", "in check", "checks"],
         "An attack on the king. The player in check must get out of it at once: move the king, capture the attacker, or block the attack."),
        ("Checkmate", ["checkmate", "checkmated", "mate", "mate-in-one"],
         "A check the king can't escape. Checkmate ends the game, and the side that gives it wins."),
        ("Development", ["develop", "develops", "development", "developing", "developed", "undeveloped"],
         "Moving pieces off their starting squares to active posts, mainly knights and bishops in the opening. Quick development is the first goal of every opening."),
        ("Diagonal", ["diagonal", "diagonals", "diagonally", "long diagonal"],
         "A slanting line of same-colored squares. Bishops and the queen move along diagonals."),
        ("Discovered attack", ["discovered attack", "discovered check"],
         "Moving one piece out of the way so a piece behind it attacks. Two threats at once are often impossible to meet."),
        ("En passant", ["en passant"],
         "\u{201C}In passing\u{201D}: if a pawn jumps two squares and lands beside an enemy pawn, that pawn may capture it as if it had moved only one square, but only on the very next move."),
        ("Endgame", ["endgame", "endgames"],
         "The final phase of the game, when few pieces are left. Kings become active fighters, and passed pawns become very powerful."),
        ("Fianchetto", ["fianchetto", "fianchettoed"],
         "Developing a bishop on b2, g2, b7 or g7 after moving the knight's pawn one square. The bishop then controls the long diagonal."),
        ("File", ["file", "files"],
         "A vertical column of squares, labelled a through h."),
        ("Fork", ["fork", "forks", "double attack"],
         "One piece attacking two or more enemy pieces at the same time. Knights are famous for forks."),
        ("Gambit", ["gambit", "gambits"],
         "An opening in which a player offers material, usually a pawn, to gain faster development, the center, or an attack."),
        ("Hanging piece", ["hanging", "hangs", "undefended", "unprotected", "not safely protected", "not safely defended"],
         "A piece that can be captured for free (or for less than it is worth) because it isn't defended well enough. Before every move, check that none of your pieces are left hanging!"),
        ("Initiative", ["initiative"],
         "Being the one making threats. The player with the initiative forces the opponent to react instead of carrying out their own plans."),
        ("Kingside & queenside", ["kingside", "queenside"],
         "The half of the board where the kings start (files e\u{2013}h) and the half where the queens start (files a\u{2013}d)."),
        ("Light- & dark-squared bishop", ["light-squared bishop", "dark-squared bishop", "good bishop"],
         "Each side has one bishop that lives on light squares and one on dark squares, forever. A \u{201C}good\u{201D} bishop isn't blocked by its own pawns."),
        ("Material", ["material"],
         "The pieces each side has, counted in points: pawn 1, knight 3, bishop 3, rook 5, queen 9. Being \u{201C}up material\u{201D} usually wins."),
        ("Middlegame", ["middlegame"],
         "The phase after the opening, when the pieces are developed and the real fight, with plans, attacks and tactics, begins."),
        ("Minor & major pieces", ["minor piece", "minor pieces", "major piece", "major pieces"],
         "Knights and bishops are minor pieces (worth about 3). Rooks and queens are major pieces (5 and 9)."),
        ("Open file", ["open file", "half-open file", "open lines"],
         "A file with no pawns on it, or no pawns of your own (half-open). Rooks and queens are strongest on open files."),
        ("Opening", ["opening", "openings"],
         "The first phase of the game. Goals: control the center, develop pieces, and castle. Popular sequences have names, like the Italian Game or the Sicilian Defense."),
        ("Passed pawn", ["passed pawn", "passed pawns"],
         "A pawn with no enemy pawns in front of it on its own or neighboring files. Nothing but pieces can stop it from promoting."),
        ("Pawn chain", ["pawn chain"],
         "Pawns linked diagonally, each protecting the next. Attack a chain at its base: the pawn nobody protects."),
        ("Pin", ["pin", "pins", "pinned", "pinning"],
         "An attack on a piece that can't move without exposing a more valuable piece behind it. If that piece is the king, moving is illegal."),
        ("Promotion", ["promotion", "promote", "promotes", "promoting", "underpromotion"],
         "A pawn that reaches the last rank becomes a queen, rook, bishop or knight. Almost always a queen."),
        ("Rank", ["rank", "ranks", "7th rank", "last rank"],
         "A horizontal row of squares, numbered 1 to 8 from White's side."),
        ("Sacrifice", ["sacrifice", "sacrifices"],
         "Giving up material on purpose to gain something bigger, such as an attack on the king or a winning endgame."),
        ("Skewer", ["skewer"],
         "Like a pin in reverse: a valuable piece is attacked and, when it moves away, a less valuable piece behind it is captured."),
        ("Space", ["space"],
         "The part of the board a player controls. More space gives your pieces room to move and cramps the opponent."),
        ("Stalemate", ["stalemate"],
         "The player to move has no legal moves but is not in check. The game is a draw, a frequent accident when the winning side forgets to leave the enemy king a square."),
        ("Tempo", ["tempo", "tempi", "with tempo", "gain time"],
         "A unit of time: one move. Gaining a tempo (developing while making a threat) means the opponent wastes a move responding."),
        ("Threat", ["threat", "threats", "threatens", "threaten"],
         "A move that attacks something, such as a piece or the king, and must be answered or it will be captured next move."),
        ("Trade", ["trade", "trades", "trading", "exchange", "recapture", "recaptures"],
         "Capturing a piece and letting the opponent capture one back. Even trades (equal value) are good when you're ahead in material."),
        ("Weak square", ["weak point", "weakest square", "weak square", "weak points"],
         "A square the opponent can't easily defend, especially near the king. At the start, f7 (and f2 for White) is protected only by the king."),
        ("Zugzwang", ["zugzwang"],
         "A position where any move makes things worse, so a player would rather pass. Common in endgames."),
        ("Draw rules", ["threefold repetition", "50-move rule", "fifty-move rule", "insufficient material"],
         "Besides stalemate, a game is drawn if the same position appears three times, if 50 moves pass on each side without a capture or pawn move, or if neither side has enough material left to checkmate."),
    ]
}
