import XCTest
@testable import ChessCore

final class ChessCoreTests: XCTestCase {
    func perft(_ p: Position, _ depth: Int) -> Int {
        if depth == 0 { return 1 }
        return p.legalMoves().reduce(0) { $0 + perft(p.making($1), depth - 1) }
    }

    func testPerftStart() {
        XCTAssertEqual(perft(.standard, 1), 20)
        XCTAssertEqual(perft(.standard, 2), 400)
        XCTAssertEqual(perft(.standard, 3), 8902)
    }

    func testPerftKiwipete() {
        // Exercises castling, en passant, promotions and pins.
        let p = Position(fen: "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")!
        XCTAssertEqual(perft(p, 1), 48)
        XCTAssertEqual(perft(p, 2), 2039)
        XCTAssertEqual(perft(p, 3), 97862)
    }

    func testPerftPosition3() {
        let p = Position(fen: "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")!
        XCTAssertEqual(perft(p, 4), 43238)
    }

    func testFENRoundTrip() {
        XCTAssertEqual(Position.standard.fen, Position.startFEN)
    }

    func testSAN() {
        var p = Position.standard
        for s in ["e4", "e5", "Nf3", "Nc6", "Bb5", "a6", "Bxc6", "dxc6", "O-O"] {
            guard let m = p.move(fromText: s) else { return XCTFail("no move \(s)") }
            XCTAssertEqual(p.san(m), s)
            p = p.making(m)
        }
    }

    func testFindsMateInOne() {
        // Scholar's mate pattern: Qxf7#
        let p = Position(fen: "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 4 4")!
        let a = Engine().analyze(p, settings: .tutor)
        XCTAssertEqual(a.bestMove.map(p.san), "Qxf7#")
        let note = Tutor.hint(for: a.bestMove!, in: p, analysis: a)
        XCTAssertTrue(note.reasons.first!.contains("Checkmate"))
    }

    func testWinsHangingQueen() {
        let p = Position(fen: "rnb1kbnr/pppp1ppp/8/4p1q1/4P3/3P4/PPP2PPP/RNBQKBNR w KQkq - 1 3")!
        let a = Engine().analyze(p, settings: .tutor)
        XCTAssertEqual(a.bestMove.map(p.san), "Bxg5")
        let why = Tutor.reasons(for: a.bestMove!, in: p, speaker: .you)
        XCTAssertTrue(why.contains { $0.contains("for free") }, "\(why)")
    }

    func testForkExplanation() {
        // Knight fork of king and rook: Nc7+
        let p = Position(fen: "r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1")!
        let m = p.move(fromText: "Nc7+")!
        let why = Tutor.reasons(for: m, in: p, speaker: .you)
        XCTAssertTrue(why.contains { $0.contains("fork") }, "\(why)")
    }

    func testPinExplanation() {
        let p = Position(fen: "4k3/8/2n5/8/8/8/8/4KB2 w - - 0 1")!
        let m = p.move(fromText: "Bb5")!
        let why = Tutor.reasons(for: m, in: p, speaker: .you)
        XCTAssertTrue(why.contains { $0.contains("Pins") }, "\(why)")
    }

    func testFeedbackFlagsBlunder() {
        let p = Position.standard.making(Position.standard.move(fromText: "e4")!)
        let p2 = p.making(p.move(fromText: "e5")!)
        let a = Engine().analyze(p2, settings: .tutor)
        let bad = p2.move(fromText: "Ba6")! // gives a bishop away
        let note = Tutor.feedback(for: bad, in: p2, analysis: a)
        XCTAssertEqual(note.tone, .bad, note.headline)
        print(note.headline, note.reasons, note.warnings)
    }

    func testSEE() {
        // Pawn defended by pawn, attacked by queen: losing capture.
        let p = Position(fen: "4k3/3p4/4p3/8/8/8/4Q3/4K3 w - - 0 1")!
        XCTAssertLessThan(p.staticExchange(on: 44, by: .white), 0)
        XCTAssertFalse(p.isHanging(44))
    }

    func testAllLevelsProduceMovesQuickly() {
        let p = Position(fen: "r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4")!
        for level in Difficulty.minLevel...Difficulty.maxLevel {
            let start = Date()
            let (m, a) = Engine().chooseMove(p, settings: Difficulty.settings(level))
            let t = Date().timeIntervalSince(start)
            XCTAssertNotNil(m)
            print("level \(level): \(m.map(p.san) ?? "-") depth \(a.depth) nodes \(a.nodes) \(String(format: "%.2f", t))s")
            XCTAssertLessThan(t, Difficulty.settings(level).timeLimit + 1.5)
        }
    }

    /// Plays whole games the way the app does (tutor hint -> feedback -> computer move + explanation).
    func testFullGameFlowSmoke() {
        for level in [1, 5] {
            var pos = Position.standard
            var keys = [pos.repetitionKey]
            var plies = 0
            while plies < 160 {
                let legal = pos.legalMoves()
                if legal.isEmpty || pos.halfmoveClock >= 100 || pos.hasInsufficientMaterial { break }
                if keys.filter({ $0 == keys.last }).count >= 3 { break }
                let move: Move
                if pos.sideToMove == .white {
                    let a = Engine().analyze(pos, settings: .tutor)
                    let hint = Tutor.hint(for: a.bestMove!, in: pos, analysis: a)
                    XCTAssertFalse(hint.reasons.isEmpty)
                    // Player sometimes ignores the hint.
                    move = plies % 6 == 0 ? legal.randomElement()! : a.bestMove!
                    let fb = Tutor.feedback(for: move, in: pos, analysis: a)
                    if plies < 8 || plies % 20 == 0 {
                        print("[\(pos.fullmoveNumber)] HINT \(hint.headline) | \(hint.reasons.joined(separator: " / "))")
                        print("     FEEDBACK \(fb.headline) \(fb.warnings)")
                    }
                } else {
                    move = Engine().chooseMove(pos, settings: Difficulty.settings(level)).move!
                    let note = Tutor.computerMove(move, in: pos)
                    XCTAssertFalse(note.reasons.isEmpty)
                    if plies < 8 || plies % 20 == 1 {
                        print("     CPU \(note.headline) | \(note.reasons.joined(separator: " / ")) \(note.warnings)")
                    }
                }
                pos = pos.making(move)
                keys.append(pos.repetitionKey)
                plies += 1
            }
            print("level \(level) game ended after \(plies) plies: \(pos.fen)")
        }
    }
}

final class OpeningAndGlossaryTests: XCTestCase {
    func testEveryBookLineIsLegalAndExplained() {
        for o in OpeningBook.openings {
            var pos = Position.standard
            for (i, san) in o.moves.enumerated() {
                guard let m = pos.move(fromText: san) else {
                    return XCTFail("\(o.name): illegal move \(san) at ply \(i + 1)")
                }
                if o.isLesson {
                    XCTAssertNotNil(OpeningBook.why(after: Array(o.moves.prefix(i)), next: san), "\(o.name): no note for \(san) at ply \(i + 1)")
                }
                pos = pos.making(m)
            }
            if o.isLesson {
                XCTAssertFalse(o.summary.isEmpty)
                XCTAssertFalse(o.keyIdeas.isEmpty)
            }
        }
    }

    func testOpeningNames() {
        XCTAssertEqual(OpeningBook.name(for: ["e4"])?.name, "King's Pawn Opening")
        XCTAssertEqual(OpeningBook.name(for: ["e4", "e5", "Nf3", "Nc6", "Bc4"])?.name, "Italian Game")
        XCTAssertEqual(OpeningBook.name(for: ["e4", "e5", "Nf3", "Nc6", "Bc4", "Bc5", "c3"])?.name, "Italian Game: Giuoco Piano")
        XCTAssertEqual(OpeningBook.name(for: ["e4", "c5", "Nf3"])?.name, "Sicilian Defense")
        XCTAssertEqual(OpeningBook.newlyNamed(["d4", "d5", "c4"])?.name, "Queen's Gambit")
        XCTAssertNil(OpeningBook.newlyNamed(["d4", "d5", "c4", "e6", "Nc3"]))
        XCTAssertEqual(OpeningBook.continuations(after: ["e4", "e5", "Nf3", "Nc6"]).sorted(), ["Bb5", "Bc4", "Nc3", "d4"])
        XCTAssertEqual(OpeningBook.formatLine(["e4", "e5", "Nf3"]), "1.e4 e5 2.Nf3")
        XCTAssertEqual(OpeningBook.lessons.count, 16)
    }

    func testOpeningHintNote() {
        let pos = Position.standard
        let m = pos.move(fromText: "e4")!
        let note = Tutor.openingHint(for: m, in: pos, analysis: nil, why: OpeningBook.why(after: [], next: "e4")!,
                                     openingName: "King's Pawn Opening", practicing: true)
        XCTAssertEqual(note.headline, "Play Pawn e2 to e4  (e4)")
        XCTAssertTrue(note.reasons[0].contains("center"))
    }

    func testGlossarySegments() {
        let segs = Glossary.segments(in: "Creates a fork: it pins the knight. Another fork here.")
        let linked = segs.compactMap(\.termID)
        XCTAssertEqual(linked, ["fork", "pin"])
        XCTAssertEqual(segs.map(\.text).joined(), "Creates a fork: it pins the knight. Another fork here.")
        // Longer terms win, and "check" doesn't match inside "checkmate".
        XCTAssertEqual(Glossary.segments(in: "Checkmate with a passed pawn").compactMap(\.termID), ["checkmate", "passed-pawn"])
        XCTAssertGreaterThan(Glossary.entries.count, 35)
        XCTAssertEqual(Set(Glossary.entries.map(\.id)).count, Glossary.entries.count)
    }

    func testTutorTextLinksTerms() {
        let p = Position(fen: "r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1")!
        let why = Tutor.reasons(for: p.move(fromText: "Nc7+")!, in: p, speaker: .you)
        let ids = why.flatMap { Glossary.segments(in: $0).compactMap(\.termID) }
        XCTAssertTrue(ids.contains("fork"), "\(ids)")
        XCTAssertTrue(ids.contains("check"), "\(ids)")
    }
}
