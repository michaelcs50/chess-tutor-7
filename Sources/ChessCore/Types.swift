import Foundation

// MARK: - Colors & pieces

public enum PieceColor: Int, Sendable, Hashable, Codable, CaseIterable {
    case white = 0, black = 1

    public var opposite: PieceColor { self == .white ? .black : .white }
    public var name: String { self == .white ? "White" : "Black" }

    /// Direction pawns of this color travel, in ranks.
    public var forward: Int { self == .white ? 1 : -1 }
    /// Rank (0-based) the pieces start on.
    public var homeRank: Int { self == .white ? 0 : 7 }
    /// Rank (0-based) where pawns promote.
    public var promotionRank: Int { self == .white ? 7 : 0 }
}

public enum PieceKind: Int, Sendable, Hashable, CaseIterable, Codable {
    case pawn, knight, bishop, rook, queen, king

    /// Material value in centipawns.
    public var value: Int {
        switch self {
        case .pawn: return 100
        case .knight: return 320
        case .bishop: return 330
        case .rook: return 500
        case .queen: return 900
        case .king: return 20_000
        }
    }

    /// The traditional "points" a beginner learns (pawn = 1 ... queen = 9).
    public var points: Int {
        switch self {
        case .pawn: return 1
        case .knight, .bishop: return 3
        case .rook: return 5
        case .queen: return 9
        case .king: return 0
        }
    }

    public var name: String {
        switch self {
        case .pawn: return "pawn"
        case .knight: return "knight"
        case .bishop: return "bishop"
        case .rook: return "rook"
        case .queen: return "queen"
        case .king: return "king"
        }
    }

    public var capitalizedName: String { name.prefix(1).uppercased() + name.dropFirst() }

    /// Letter used in algebraic notation (empty for pawns).
    public var sanLetter: String {
        switch self {
        case .pawn: return ""
        case .knight: return "N"
        case .bishop: return "B"
        case .rook: return "R"
        case .queen: return "Q"
        case .king: return "K"
        }
    }

    var fenLetter: Character {
        switch self {
        case .pawn: return "p"
        case .knight: return "n"
        case .bishop: return "b"
        case .rook: return "r"
        case .queen: return "q"
        case .king: return "k"
        }
    }

    public var isSlider: Bool { self == .bishop || self == .rook || self == .queen }
    public var isMinor: Bool { self == .knight || self == .bishop }
}

public struct Piece: Hashable, Sendable, Codable {
    public let kind: PieceKind
    public let color: PieceColor

    public init(_ kind: PieceKind, _ color: PieceColor) {
        self.kind = kind
        self.color = color
    }

    public var value: Int { kind.value }

    /// Solid chess glyph (the UI draws white pieces as white-filled outlines).
    public var solidGlyph: String {
        let base: String
        switch kind {
        case .king: base = "\u{265A}"
        case .queen: base = "\u{265B}"
        case .rook: base = "\u{265C}"
        case .bishop: base = "\u{265D}"
        case .knight: base = "\u{265E}"
        case .pawn: base = "\u{265F}"
        }
        return base + "\u{FE0E}" // force text (not emoji) presentation
    }

    public var outlineGlyph: String {
        let base: String
        switch kind {
        case .king: base = "\u{2654}"
        case .queen: base = "\u{2655}"
        case .rook: base = "\u{2656}"
        case .bishop: base = "\u{2657}"
        case .knight: base = "\u{2658}"
        case .pawn: base = "\u{2659}"
        }
        return base + "\u{FE0E}"
    }

    var fenCharacter: Character {
        let c = kind.fenLetter
        return color == .white ? Character(c.uppercased()) : c
    }

    init?(fen: Character) {
        let color: PieceColor = fen.isUppercase ? .white : .black
        switch fen.lowercased() {
        case "p": self.init(.pawn, color)
        case "n": self.init(.knight, color)
        case "b": self.init(.bishop, color)
        case "r": self.init(.rook, color)
        case "q": self.init(.queen, color)
        case "k": self.init(.king, color)
        default: return nil
        }
    }
}

// MARK: - Squares

/// Squares are 0...63 with a1 = 0, h1 = 7, a8 = 56, h8 = 63.
public enum Square {
    public static func file(_ sq: Int) -> Int { sq & 7 }
    public static func rank(_ sq: Int) -> Int { sq >> 3 }

    public static func index(file: Int, rank: Int) -> Int? {
        guard (0..<8).contains(file), (0..<8).contains(rank) else { return nil }
        return rank * 8 + file
    }

    public static func name(_ sq: Int) -> String {
        let files = Array("abcdefgh")
        return "\(files[file(sq)])\(rank(sq) + 1)"
    }

    public static func fileLetter(_ sq: Int) -> String { String(Array("abcdefgh")[file(sq)]) }

    public static func parse(_ s: String) -> Int? {
        let chars = Array(s.lowercased())
        guard chars.count == 2,
              let f = "abcdefgh".firstIndex(of: chars[0]).map({ "abcdefgh".distance(from: "abcdefgh".startIndex, to: $0) }),
              let r = Int(String(chars[1])), (1...8).contains(r) else { return nil }
        return index(file: f, rank: r - 1)
    }

    public static func isLight(_ sq: Int) -> Bool { (file(sq) + rank(sq)) % 2 == 1 }

    public static let center: [Int] = [27, 28, 35, 36] // d4 e4 d5 e5
}

// MARK: - Moves

public struct Move: Hashable, Sendable, Codable, CustomStringConvertible {
    public let from: Int
    public let to: Int
    public let promotion: PieceKind?

    public init(from: Int, to: Int, promotion: PieceKind? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    /// Long algebraic (UCI-style) notation, e.g. "e2e4" or "e7e8q".
    public var uci: String {
        Square.name(from) + Square.name(to) + (promotion.map { String($0.fenLetter) } ?? "")
    }

    public var description: String { uci }
}

public struct CastlingRights: OptionSet, Hashable, Sendable, Codable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let whiteKingside = CastlingRights(rawValue: 1)
    public static let whiteQueenside = CastlingRights(rawValue: 2)
    public static let blackKingside = CastlingRights(rawValue: 4)
    public static let blackQueenside = CastlingRights(rawValue: 8)
    public static let all: CastlingRights = [.whiteKingside, .whiteQueenside, .blackKingside, .blackQueenside]

    public static func both(_ c: PieceColor) -> CastlingRights {
        c == .white ? [.whiteKingside, .whiteQueenside] : [.blackKingside, .blackQueenside]
    }
}
