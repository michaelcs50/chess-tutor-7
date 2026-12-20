#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// Glossary of chess terms. Clicking an underlined term in the tutor's text opens it here.
struct GlossaryWindow: View {
    @EnvironmentObject private var game: GameModel
    @Binding var offset: CGSize

    var body: some View {
        RetroWindow(title: "Glossary", isActive: game.activeWindow == .glossary,
                    onClose: { game.close(.glossary) },
                    onActivate: { game.activate(.glossary) },
                    offset: $offset) {
            RetroScrollView(request: game.glossaryRequest, showsGrowBox: true) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Glossary.entries) { entry in
                        let selected = game.highlightedTerm == entry.id
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.term)
                                .font(Retro.chicago(12))
                                .foregroundColor(selected ? Retro.paper : Retro.ink)
                                .padding(.horizontal, selected ? 4 : 0)
                                .background(selected ? Retro.ink : Color.clear)
                            Text(entry.definition)
                                .font(Retro.chicago(12))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .retroScrollAnchor(entry.id)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 400, height: 440)
    }
}

/// Opening lessons: pick one and the tutor walks you through its main line, move by move.
struct OpeningsWindow: View {
    @EnvironmentObject private var game: GameModel
    @Binding var offset: CGSize

    var body: some View {
        RetroWindow(title: "Opening Lessons", isActive: game.activeWindow == .openings,
                    onClose: { game.close(.openings) },
                    onActivate: { game.activate(.openings) },
                    offset: $offset) {
            RetroScrollView(showsGrowBox: true) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Openings are well-tested ways to start a game. Each lesson plays the main line with you and explains every move. You'll learn the opening's name, its plan, and why each move is good.")
                        .font(Retro.chicago(12))
                        .fixedSize(horizontal: false, vertical: true)
                    section("Openings for White", side: .white)
                    section("Defenses for Black", side: .black)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 460, height: 500)
    }

    @ViewBuilder
    private func section(_ title: String, side: PieceColor) -> some View {
        Text(title)
            .font(Retro.chicago(12))
            .foregroundColor(Retro.paper)
            .padding(.horizontal, 5)
            .background(Retro.ink)
            .padding(.top, 4)
        ForEach(OpeningBook.lessons.filter { $0.side == side }) { lesson in
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(lesson.name).font(Retro.chicago(12))
                    Spacer()
                    Button {
                        game.startLesson(lesson)
                    } label: {
                        Text(verbatim: game.practice?.id == lesson.id ? "Restart" : "Practice")
                    }
                    .buttonStyle(RetroButtonStyle())
                }
                Text(lesson.summary)
                    .font(Retro.chicago(12))
                    .fixedSize(horizontal: false, vertical: true)
                Text(lesson.lineText)
                    .font(Retro.mono(10))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .overlay(Rectangle().strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1])))
            .retroScrollAnchor(lesson.id)
        }
    }
}

struct RulesWindow: View {
    @EnvironmentObject private var game: GameModel
    @Binding var offset: CGSize

    var body: some View {
        RetroWindow(title: "Chess Rules", isActive: game.activeWindow == .rules,
                    onClose: { game.close(.rules) },
                    onActivate: { game.activate(.rules) },
                    offset: $offset) {
            RetroScrollView(showsGrowBox: true) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(Tutor.ruleBook.enumerated()), id: \.offset) { index, section in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(section.title).font(Retro.chicago(12)).underline()
                            GlossaryText(text: section.body)
                        }
                        .retroScrollAnchor(index)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 460, height: 480)
    }
}
#endif
