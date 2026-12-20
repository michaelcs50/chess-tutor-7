import Foundation

/// One message shown in the tutor's dialog box.
public struct TutorNote: Identifiable, Sendable, Hashable {
    public enum Tone: Sendable, Hashable { case info, good, caution, bad }
    public enum Kind: Sendable, Hashable { case welcome, hint, feedback, computer, piece, gameOver, opening }

    public let id = UUID()
    public var kind: Kind
    public var tone: Tone
    /// Short label, e.g. "Hint" or "Computer's Move".
    public var title: String
    /// The main sentence.
    public var headline: String
    /// How the moving piece (or the special move) works, per the rules.
    public var rule: String?
    /// Why the move is played, based on the position.
    public var reasons: [String]
    /// Dangers to look out for.
    public var warnings: [String]
    /// Evaluation summary, e.g. "You're slightly better."
    public var footer: String?

    public init(kind: Kind, tone: Tone, title: String, headline: String, rule: String? = nil,
                reasons: [String] = [], warnings: [String] = [], footer: String? = nil) {
        self.kind = kind
        self.tone = tone
        self.title = title
        self.headline = headline
        self.rule = rule
        self.reasons = reasons
        self.warnings = warnings
        self.footer = footer
    }
}

/// Generates the plain-English teaching text: the rules behind a move and the reasons for it.
public enum Tutor {
    public enum Speaker { case you, computer }

    // MARK: Rules

    public static func rule(for kind: PieceKind) -> String {
        switch kind {
        case .pawn:
            return "Pawns move straight forward one square (or two from their starting square) but capture one square diagonally forward. They never move backward."
        case .knight:
            return "Knights move in an \u{201C}L\u{201D}: two squares in one direction, then one square to the side. The knight is the only piece that can jump over others."
        case .bishop:
            return "Bishops slide any number of squares diagonally, as long as nothing is in the way. A bishop stays on its starting color for the whole game."
        case .rook:
            return "Rooks slide any number of squares horizontally or vertically, as long as nothing is in the way."
        case .queen:
            return "The queen is the most powerful piece: she slides any number of squares in a straight line or along a diagonal \u{2014} a rook and bishop combined."
        case .king:
            return "The king moves one square in any direction. He may never move onto a square the enemy attacks, and if he is attacked (\u{201C}check\u{201D}) you must deal with it at once."
        }
    }

    /// Extra rule text for special moves (castling, en passant, promotion, check).
    public static func specialRule(for m: Move, in pos: Position) -> String? {
        if pos.isCastle(m) {
            return "Castling is the one move where two pieces move at once: the king slides two squares toward a rook, and that rook hops to the square on the king's other side. It's only allowed if neither piece has moved yet, the squares between them are empty, and the king is not in check, doesn't pass through an attacked square, and doesn't land in check."
        }
        if pos.isEnPassant(m) {
            return "En passant (\u{201C}in passing\u{201D}): when a pawn jumps two squares and lands right beside an enemy pawn, that enemy pawn may capture it as if it had moved only one square \u{2014} but only on the very next move."
        }
        if m.promotion != nil {
            return "Promotion: when a pawn reaches the far side of the board it must be exchanged for a queen, rook, bishop or knight of the same color."
        }
        return nil
    }

    public static func fullRule(for m: Move, in pos: Position) -> String {
        guard let p = pos[m.from] else { return "" }
        if let special = specialRule(for: m, in: pos) { return special }
        return rule(for: p.kind)
    }

    // MARK: Move descriptions

    /// Beginner-friendly description, e.g. "Knight g1 \u{2192} f3".
    public static func plainMove(_ m: Move, in pos: Position) -> String {
        guard let p = pos[m.from] else { return m.uci }
        if pos.isCastle(m) { return m.to > m.from ? "Castle kingside" : "Castle queenside" }
        let verb = pos.isCapture(m) ? " takes " : " to "
        var s = p.kind.capitalizedName + " " + Square.name(m.from) + verb + Square.name(m.to)
        if pos.isEnPassant(m) { s += " (en passant)" }
        if let promo = m.promotion { s += ", promoting to a \(promo.name)" }
        return s
    }

    // MARK: Reasons

    /// Explains *why* a move is useful, given the pieces on the board.
    public static func reasons(for m: Move, in pos: Position, speaker: Speaker) -> [String] {
        guard let piece = pos[m.from] else { return [] }
        let me = piece.color, them = me.opposite
        let after = pos.making(m)
        let you = speaker == .you
        let own = you ? "your" : "its"
        let subject = you ? "you" : "the computer"
        let opponent = you ? "your opponent" : "you"
        func enemyPiece(_ sq: Int) -> String {
            guard let p = after[sq] ?? pos[sq] else { return Square.name(sq) }
            return (you ? "the enemy " : "your ") + p.kind.name + " on " + Square.name(sq)
        }
        func ownPiece(_ sq: Int, _ kind: PieceKind) -> String { "\(own) \(kind.name) on \(Square.name(sq))" }

        var out: [String] = []
        let replies = after.legalMoves()

        // Checkmate ends the discussion.
        if after.inCheck && replies.isEmpty {
            return [you
                ? "Checkmate! The enemy king is in check and has no legal way to escape \u{2014} you win the game."
                : "Checkmate. Your king is attacked and there is no move that gets it out of check."]
        }

        // Dealing with check.
        if pos.inCheck, let king = pos.kingSquare(me) {
            let checkers = pos.attackers(of: king, by: them)
            if piece.kind == .king {
                out.append("\(own.capitalized) king is in check, and every check must be answered. Stepping to \(Square.name(m.to)) moves the king to a square that isn't attacked.")
            } else if checkers.contains(m.to) {
                out.append("\(own.capitalized) king is in check. Capturing the checking piece is often the best answer: it removes the threat entirely.")
            } else {
                out.append("\(own.capitalized) king is in check. Putting the \(piece.kind.name) in the way blocks the attack. (The three ways out of check: move the king, capture the attacker, or block.)")
            }
        }

        if pos.isCastle(m) {
            out.append("Castling gets the king out of the busy center to a corner sheltered by pawns, and brings the rook toward the middle where it can join the game. Most strong players castle in the first ten moves.")
        }

        if let promo = m.promotion {
            if promo == .queen {
                out.append("The pawn has reached the last rank and becomes a brand-new queen \u{2014} worth 9 points instead of 1!")
            } else {
                out.append("Promoting to a \(promo.name) instead of a queen (an \u{201C}underpromotion\u{201D}) \u{2014} occasionally a queen would cause stalemate, or a knight gives a crucial check.")
            }
        }

        // Captures and trades.
        if let victim = pos.capturedPiece(m) {
            let victimName = (you ? "the enemy " : "your ") + victim.kind.name
            let recapturable = after.isAttacked(m.to, by: them)
            let see = pos.isEnPassant(m)
                ? (recapturable ? 0 : victim.value)
                : pos.staticExchange(on: m.to, by: me, firstFrom: m.from)
            let pts = victim.kind.points
            if !recapturable {
                out.append("Captures \(victimName) for free \u{2014} nothing can take back. That's +\(pts) point\(pts == 1 ? "" : "s") of material (pawn 1, knight/bishop 3, rook 5, queen 9).")
            } else if see > 60 {
                out.append("Wins material: \(subject) take\(you ? "" : "s") \(victimName) (\(pts) points), and even if the \(piece.kind.name) is recaptured, \(you ? "you come" : "it comes") out ahead.")
            } else if see >= -60 {
                out.append("An even trade: \(piece.kind.name) for \(victim.kind.name). Trading is smart when you're ahead in material (fewer pieces make an advantage easier to win) or to remove an active enemy piece.")
            } else {
                out.append("A sacrifice: \(subject) give\(you ? "" : "s") up material on purpose, because the engine calculated that the attack that follows is worth more.")
            }
        }

        // Check (not mate).
        if after.inCheck {
            out.append("Gives check! The king is attacked, so \(opponent) must respond to it right away \u{2014} a check forces the opponent's hand and keeps the initiative.")
        }

        // Forks and threats.
        let targets = threatenedTargets(in: after, by: m.to)
        let moverSafe = !after.isHanging(m.to)
        if targets.count >= 2 && moverSafe {
            let names = targets.prefix(3).map { after[$0]?.kind == .king ? (you ? "the enemy king" : "your king") : enemyPiece($0) }
            out.append("Creates a fork: the \(piece.kind.name) attacks \(listJoin(names)) at the same time. Only one can be saved!")
        } else if let t = targets.first(where: { after[$0]?.kind != .king }), moverSafe {
            // Only mention it if the move created the threat.
            if !pos.attackedSquares(from: m.from).contains(t) || piece.kind == .pawn {
                out.append("Threatens \(enemyPiece(t)): it's attacked and can't simply be ignored.")
            }
        }

        // Pins.
        if let pin = pinCreated(in: after, by: m.to) {
            let behind = after[pin.behind]!
            if behind.kind == .king {
                out.append("Pins \(enemyPiece(pin.pinned)) to the king: it's now illegal for that piece to move, because that would expose the king to check.")
            } else {
                out.append("Pins \(enemyPiece(pin.pinned)) to the \(behind.kind.name) behind it: if the pinned piece moves, the more valuable \(behind.kind.name) can be captured.")
            }
        }

        // Escaping an attack.
        if pos.isHanging(m.from) && !after.isHanging(m.to) && !(pos.inCheck && piece.kind == .king) {
            let attacker = pos.leastValuableAttacker(of: m.from, by: them).flatMap { pos[$0] }
            let by = attacker.map { " by the \($0.kind.name)" } ?? ""
            out.append("Rescues \(own) \(piece.kind.name), which was under attack\(by) and not safely protected. Before every move, look at which of your pieces are attacked!")
        }

        // Defending other pieces.
        var defended = 0
        for sq in pos.hangingPieces(of: me) where sq != m.from && defended < 2 {
            if after[sq]?.color == me && !after.isHanging(sq), let k = after[sq]?.kind {
                out.append("Protects \(ownPiece(sq, k)), which was in danger of being captured.")
                defended += 1
            }
        }

        // Threatening mate.
        if !after.inCheck && threatensMate(after) {
            out.append(you
                ? "Threatens checkmate on the next move! Your opponent must find a defense."
                : "It threatens checkmate on its next move \u{2014} look carefully for the danger to your king!")
        }

        // Opening principles.
        if pos.fullmoveNumber <= 12 && pos.capturedPiece(m) == nil {
            if piece.kind.isMinor && Square.rank(m.from) == me.homeRank {
                out.append("Develops a \(piece.kind.name). In the opening, bring knights and bishops off the back rank quickly so they can join the fight \u{2014} undeveloped pieces don't help.")
            }
            if piece.kind == .pawn && Square.center.contains(m.to) {
                out.append("Claims the center with a pawn. Center pawns control key squares and open lines for the bishops and queen.")
            }
            if piece.kind == .queen && pos.fullmoveNumber <= 6 {
                out.append("Brings the queen out early. This can create threats, but be careful: the opponent can gain time by attacking her with minor pieces.")
            }
        }

        // Center control.
        let centerBefore = pos.attackedSquares(from: m.from).filter(Square.center.contains).count
        let centerAfter = after.attackedSquares(from: m.to).filter(Square.center.contains).count
        if centerAfter > centerBefore && !(piece.kind == .pawn && Square.center.contains(m.to)) && piece.kind != .king {
            out.append("Increases control of the center (d4, e4, d5, e5). Pieces in or aimed at the center reach more of the board.")
        }

        // Rooks.
        if piece.kind == .rook && !pos.isCastle(m) {
            let file = Square.file(m.to)
            let ownPawns = after.pawns(onFile: file, color: me)
            let theirPawns = after.pawns(onFile: file, color: them)
            if Square.file(m.from) != file {
                if ownPawns == 0 && theirPawns == 0 {
                    out.append("Puts the rook on an open file (no pawns at all), where it can attack all the way into enemy territory.")
                } else if ownPawns == 0 {
                    out.append("Puts the rook on a half-open file (none of \(own) pawns on it), pressuring the enemy pawn there.")
                }
            }
            let seventh = me == .white ? 6 : 1
            if Square.rank(m.to) == seventh && Square.rank(m.from) != seventh {
                out.append("A rook on the 7th rank attacks the enemy's pawns from behind and can trap the king on the back rank.")
            }
        }

        // Passed pawns.
        if piece.kind == .pawn && m.promotion == nil && after.isPassedPawn(m.to) {
            let advanced = me == .white ? Square.rank(m.to) >= 4 : Square.rank(m.to) <= 3
            if advanced {
                out.append("Advances a passed pawn \u{2014} no enemy pawn can stop it, so it's racing toward promotion. \u{201C}Passed pawns must be pushed!\u{201D}")
            }
        }

        // Fallback: quiet positional improvement.
        if out.isEmpty {
            let mobBefore = pos.attackedSquares(from: m.from).count
            let mobAfter = after.attackedSquares(from: m.to).count
            let gain = Engine.placementBonus(piece, at: m.to) - Engine.placementBonus(piece, at: m.from)
            if mobAfter > mobBefore + 1 && piece.kind != .king {
                out.append("A quiet improving move: the \(piece.kind.name) goes from controlling \(mobBefore) squares to \(mobAfter). Active pieces win games.")
            } else if gain > 0 {
                let tip = piece.kind == .knight ? " Knights are strongest near the center (\u{201C}a knight on the rim is dim\u{201D})." : ""
                out.append("Moves the \(piece.kind.name) to a better square, \(Square.name(m.to)).\(tip)")
            } else if piece.kind == .king {
                out.append(after.board.compactMap({ $0 }).filter({ $0.kind == .queen }).isEmpty
                    ? "In the endgame the king becomes a fighting piece \u{2014} bring it toward the center and the action."
                    : "A safe king move that keeps everything protected.")
            } else {
                out.append("A quiet, safe move. There are no tactics available right now, so it keeps everything protected and prepares for later.")
            }
        }

        // Honesty about pieces left en prise.
        if after.isHanging(m.to) && pos.capturedPiece(m) == nil && !after.inCheck {
            out.append("Note: the \(piece.kind.name) can be captured on \(Square.name(m.to)) \u{2014} \(you ? "the tutor" : "the computer") judged the follow-up to be worth it.")
        }
        return out
    }

    /// Enemy pieces the piece on `sq` attacks that are worth attacking (more valuable, or not safely defended, or the king).
    static func threatenedTargets(in pos: Position, by sq: Int) -> [Int] {
        guard let p = pos[sq] else { return [] }
        return pos.attackedSquares(from: sq).filter { t in
            guard let q = pos[t], q.color != p.color else { return false }
            if q.kind == .king { return true }
            return q.value > p.value + 50 || pos.staticExchange(on: t, by: p.color, firstFrom: sq) > 0
        }
        .sorted { (pos[$0]?.value ?? 0) > (pos[$1]?.value ?? 0) }
    }

    /// Detects a pin created by the slider on `sq`.
    static func pinCreated(in pos: Position, by sq: Int) -> (pinned: Int, behind: Int)? {
        guard let p = pos[sq], p.kind.isSlider else { return nil }
        for dir in Position.directionIndices(for: p.kind) {
            var first: Int? = nil
            for s in Position.rays[dir][sq] {
                guard let q = pos[s] else { continue }
                if q.color == p.color { break }
                guard let f = first else {
                    if q.kind == .king { break }
                    first = s
                    continue
                }
                if q.kind == .king || q.value > (pos[f]?.value ?? 0) {
                    return (f, s)
                }
                break
            }
        }
        return nil
    }

    /// Would the side that just moved have a mate-in-one if it could move again?
    static func threatensMate(_ after: Position) -> Bool {
        let probe = after.passing()
        for m in probe.legalMoves() {
            let a = probe.making(m)
            if a.inCheck && a.legalMoves().isEmpty { return true }
        }
        return false
    }

    static func listJoin(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return items[0] + " and " + items[1]
        default: return items.dropLast().joined(separator: ", ") + ", and " + items.last!
        }
    }

    // MARK: Evaluation text

    /// `score` is from `perspective`'s point of view (the human player).
    public static func evaluationText(score: Int, pos: Position, player: PieceColor) -> String {
        let material = "Material: you \(pos.points(player)), computer \(pos.points(player.opposite))."
        if Engine.isMateScore(score) {
            let n = Engine.mateDistance(score)
            return score > 0
                ? "You have a forced checkmate in \(n)! \(material)"
                : "Danger: the computer has a forced checkmate in \(n). \(material)"
        }
        let verdict: String
        switch score {
        case ..<(-400): verdict = "The computer is winning."
        case -400 ..< -150: verdict = "The computer is clearly better."
        case -150 ..< -40: verdict = "The computer has a slight edge."
        case -40 ... 40: verdict = "The position is about equal."
        case 41 ... 150: verdict = "You have a slight edge."
        case 151 ... 400: verdict = "You are clearly better."
        default: verdict = "You are winning!"
        }
        return "\(verdict) \(material)"
    }

    // MARK: Notes

    public static func hint(for m: Move, in pos: Position, analysis: Analysis?) -> TutorNote {
        let player = pos.sideToMove
        return TutorNote(
            kind: .hint, tone: .info, title: "Hint",
            headline: "Try \(plainMove(m, in: pos))  (\(pos.san(m)))",
            rule: fullRule(for: m, in: pos),
            reasons: reasons(for: m, in: pos, speaker: .you),
            footer: analysis.map { evaluationText(score: $0.score, pos: pos, player: player) }
        )
    }

    /// A hint that follows opening theory: the book move, why it's played, and which opening it belongs to.
    public static func openingHint(for m: Move, in pos: Position, analysis: Analysis?, why: String,
                                   openingName: String?, practicing: Bool) -> TutorNote {
        let player = pos.sideToMove
        var list = [why]
        for r in Tutor.reasons(for: m, in: pos, speaker: .you).prefix(2) where !r.hasPrefix("Note:") {
            list.append(r)
        }
        var footer = openingName.map { "Opening: \($0)." } ?? ""
        if let a = analysis {
            footer += (footer.isEmpty ? "" : " ") + evaluationText(score: a.score, pos: pos, player: player)
        }
        return TutorNote(
            kind: .hint, tone: .info, title: practicing ? "Opening Lesson" : "Hint \u{00B7} Book Move",
            headline: "Play \(plainMove(m, in: pos))  (\(pos.san(m)))",
            rule: fullRule(for: m, in: pos),
            reasons: list,
            footer: footer.isEmpty ? nil : footer
        )
    }

    /// Introduces an opening the moment the game reaches it.
    public static func openingIntro(_ opening: Opening, playerColor: PieceColor) -> TutorNote {
        var reasons: [String] = []
        if !opening.summary.isEmpty { reasons.append(opening.summary) }
        reasons += opening.keyIdeas
        if reasons.isEmpty {
            reasons.append("Named openings are just well-tested sequences of good moves. Learn the ideas behind them, not only the moves.")
        }
        let theirs = opening.side != playerColor && opening.name.contains("Defense")
        return TutorNote(
            kind: .opening, tone: .info, title: "Opening",
            headline: theirs ? "The computer chose the \(opening.name)." : "This is the \(opening.name).",
            reasons: reasons,
            footer: "Main line: " + opening.lineText
        )
    }

    public static func feedback(for m: Move, in pos: Position, analysis: Analysis?) -> TutorNote {
        let san = pos.san(m)
        let after = pos.making(m)
        let me = pos.sideToMove
        let own = Array(reasons(for: m, in: pos, speaker: .you).prefix(2))
        let footer: String? = {
            guard let a = analysis, let s = a.moveScores[m] else { return nil }
            return evaluationText(score: s, pos: after, player: me)
        }()

        guard let a = analysis, let best = a.bestMove, let mine = a.moveScores[m], let top = a.moveScores[best] else {
            return TutorNote(kind: .feedback, tone: .info, title: "Your Move", headline: "You played \(san).", reasons: own, footer: footer)
        }
        let loss = top - mine
        var warnings: [String] = []
        if Engine.isMateScore(mine) && mine < 0 {
            warnings.append("This allows a forced checkmate! Before every move, ask: \u{201C}What does my opponent threaten next?\u{201D}")
        }
        for sq in after.hangingPieces(of: me).prefix(1) {
            if let k = after[sq]?.kind {
                warnings.append("Your \(k.name) on \(Square.name(sq)) is now attacked and not safely protected \u{2014} the computer can win it.")
            }
        }
        let bestSan = pos.san(best)
        let bestWhy = reasons(for: best, in: pos, speaker: .you).first
        let better = "Better was \(plainMove(best, in: pos)) (\(bestSan))" + (bestWhy.map { ": " + lowerFirst($0) } ?? ".")

        if m == best || loss <= 15 {
            return TutorNote(kind: .feedback, tone: .good, title: "Your Move",
                             headline: m == best ? "Excellent! \(san) is exactly what the tutor would play." : "Excellent! \(san) is as good as the top choice.",
                             reasons: own, footer: footer)
        } else if loss <= 60 {
            return TutorNote(kind: .feedback, tone: .good, title: "Your Move",
                             headline: "Good move: \(san).", reasons: own, footer: footer)
        } else if loss <= 150 {
            return TutorNote(kind: .feedback, tone: .caution, title: "Your Move",
                             headline: "\(san) is an inaccuracy \u{2014} playable, but not the best.",
                             reasons: own + [better], warnings: warnings, footer: footer)
        } else if loss <= 350 {
            return TutorNote(kind: .feedback, tone: .bad, title: "Your Move",
                             headline: "\(san) is a mistake.", reasons: [better], warnings: warnings, footer: footer)
        } else {
            return TutorNote(kind: .feedback, tone: .bad, title: "Your Move",
                             headline: "Oops \u{2014} \(san) is a blunder!", reasons: [better], warnings: warnings, footer: footer)
        }
    }

    public static func computerMove(_ m: Move, in pos: Position) -> TutorNote {
        let after = pos.making(m)
        let player = pos.sideToMove.opposite
        var warnings: [String] = []
        let isMate = after.inCheck && after.legalMoves().isEmpty
        if after.inCheck && !isMate {
            warnings.append("You are in check! You must get out of it this move: move your king, capture the attacking piece, or block the attack.")
        }
        for sq in after.hangingPieces(of: player).prefix(2) where !isMate {
            if let k = after[sq]?.kind {
                warnings.append("Watch out: your \(k.name) on \(Square.name(sq)) is under attack and not safely defended.")
            }
        }
        let why = reasons(for: m, in: pos, speaker: .computer)
        return TutorNote(
            kind: .computer, tone: warnings.isEmpty ? .info : .caution, title: "Computer's Move",
            headline: "The computer played \(plainMove(m, in: pos))  (\(pos.san(m))).",
            rule: specialRule(for: m, in: pos),
            reasons: why, warnings: warnings
        )
    }

    /// Shown when the player clicks one of their pieces.
    public static func pieceIntro(at sq: Int, in pos: Position) -> TutorNote? {
        guard let p = pos[sq] else { return nil }
        let legal = pos.legalMoves(from: sq)
        var rule = rule(for: p.kind)
        if p.kind == .pawn {
            rule += " A pawn that reaches the far side promotes to a stronger piece."
        }
        if p.kind == .king && !pos.castling.intersection(CastlingRights.both(p.color)).isEmpty {
            rule += " While the king and a rook haven't moved, the king can also castle: move it two squares toward that rook."
        }
        var reasons: [String] = []
        var warnings: [String] = []
        if legal.isEmpty {
            let pseudo = pos.pseudoLegalMoves().filter { $0.from == sq }
            if pos.inCheck {
                reasons.append("It can't move right now: you're in check, and none of this \(p.kind.name)'s moves would get your king out of it.")
            } else if !pseudo.isEmpty {
                reasons.append("It's pinned: moving it would expose your king to attack, and a move that leaves your own king in check is illegal.")
            } else {
                reasons.append("It has no legal moves right now \u{2014} other pieces are in its way.")
            }
        } else {
            let caps = legal.filter(pos.isCapture).count
            reasons.append("It has \(legal.count) legal move\(legal.count == 1 ? "" : "s") (marked with dots)\(caps > 0 ? ", including \(caps) capture\(caps == 1 ? "" : "s") (hollow rings)" : "").")
        }
        if pos.isHanging(sq) {
            warnings.append("This \(p.kind.name) is under attack and not safely defended!")
        }
        return TutorNote(kind: .piece, tone: .info, title: "The \(p.kind.capitalizedName)",
                         headline: "Your \(p.kind.name) on \(Square.name(sq))", rule: rule,
                         reasons: reasons, warnings: warnings)
    }

    public static func lowercasedFirst(_ s: String) -> String { lowerFirst(s) }

    static func lowerFirst(_ s: String) -> String {
        guard let f = s.first else { return s }
        return f.lowercased() + s.dropFirst()
    }

    // MARK: Rule book

    public static let ruleBook: [(title: String, body: String)] = [
        ("The Goal", "Checkmate the enemy king: attack it so that it has no way to escape. You never actually capture the king."),
        ("Setup & Turns", "White always moves first, then the players alternate, one move each. A light square is always in each player's right-hand corner."),
        ("Pawn", rule(for: .pawn)),
        ("Knight", rule(for: .knight)),
        ("Bishop", rule(for: .bishop)),
        ("Rook", rule(for: .rook)),
        ("Queen", rule(for: .queen)),
        ("King", rule(for: .king)),
        ("Capturing", "Move onto a square occupied by an enemy piece to capture it; it leaves the board. Only pawns capture differently from how they move (diagonally forward)."),
        ("Check", "A king under attack is \u{201C}in check.\u{201D} You must get out of check immediately by moving the king, capturing the attacker, or blocking the line of attack. You may never make a move that leaves your own king in check."),
        ("Castling", "Once per game, the king may move two squares toward an unmoved rook, and the rook jumps over to the other side of the king. Not allowed out of, through, or into check, or with pieces in between."),
        ("En Passant", "If a pawn jumps two squares and lands beside an enemy pawn, that pawn may capture it as though it had moved one square \u{2014} only on the very next move."),
        ("Promotion", "A pawn that reaches the last rank becomes a queen, rook, bishop or knight (almost always a queen)."),
        ("Draws", "Stalemate (the player to move has no legal moves but isn't in check), the same position three times, 50 moves each without a capture or pawn move, or too little material left to checkmate."),
        ("Piece Values", "Pawn 1, Knight 3, Bishop 3, Rook 5, Queen 9. Use these to judge trades \u{2014} but activity and king safety matter too."),
        ("Opening Tips", "Control the center, develop knights and bishops, castle early, and don't move the same piece twice without a reason."),
    ]
}
