import Foundation

/// Opponent strength levels. The app moves up one level after every completed game;
/// the player can always step back down.
public enum Difficulty {
    public static let minLevel = 1
    public static let maxLevel = 10

    public static func clamp(_ level: Int) -> Int { min(maxLevel, max(minLevel, level)) }

    public static func name(_ level: Int) -> String {
        [
            "Beginner", "Novice", "Learner", "Casual", "Club Player",
            "Tournament", "Expert", "Master", "Grandmaster", "Champion",
        ][clamp(level) - 1]
    }

    public static func blurb(_ level: Int) -> String {
        switch clamp(level) {
        case 1: return "Looks one move ahead and often makes careless moves."
        case 2: return "Grabs material it sees, but misses plenty."
        case 3: return "Thinks two moves ahead; still slips up now and then."
        case 4: return "Rarely hangs pieces. Punishes obvious mistakes."
        case 5: return "Sees short tactics three moves deep."
        case 6: return "Plays solid, mostly accurate chess."
        case 7: return "Calculates four moves deep. Expect tricks."
        case 8: return "Accurate and patient. Very few gifts."
        case 9: return "Deep calculation. Every mistake is punished."
        default: return "Full strength. Good luck!"
        }
    }

    public static func settings(_ level: Int) -> EngineSettings {
        switch clamp(level) {
        case 1: return EngineSettings(maxDepth: 1, timeLimit: 1, randomness: 250, blunderChance: 0.25, quiescence: false)
        case 2: return EngineSettings(maxDepth: 1, timeLimit: 1, randomness: 150, blunderChance: 0.12, quiescence: true)
        case 3: return EngineSettings(maxDepth: 2, timeLimit: 1.5, randomness: 110, blunderChance: 0.08)
        case 4: return EngineSettings(maxDepth: 2, timeLimit: 1.5, randomness: 60, blunderChance: 0.04)
        case 5: return EngineSettings(maxDepth: 3, timeLimit: 2, randomness: 40, blunderChance: 0.02)
        case 6: return EngineSettings(maxDepth: 3, timeLimit: 2, randomness: 20)
        case 7: return EngineSettings(maxDepth: 4, timeLimit: 2.5, randomness: 10)
        case 8: return EngineSettings(maxDepth: 4, timeLimit: 3)
        case 9: return EngineSettings(maxDepth: 5, timeLimit: 3.5)
        default: return EngineSettings(maxDepth: 6, timeLimit: 4.5)
        }
    }
}
