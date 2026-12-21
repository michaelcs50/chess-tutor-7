#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The tutor's dialog box: feedback on your move, the computer's move explained, the opening
/// you're in, and a hint for your next move with the rule behind it and the reasons for it.
/// Chess terms are dotted-underlined: click one to open the Glossary.
struct TutorPanel: View {
    @EnvironmentObject private var game: GameModel
    @State private var request: ScrollRequest? = nil

    var body: some View {
        VStack(spacing: 0) {
            RetroScrollView(request: request) {
                if let record = game.reviewRecord {
                    ReviewNotes(record: record)
                        .retroScrollAnchor("review-top")
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(game.visibleNotes.enumerated()), id: \.element.id) { index, note in
                            if index > 0 { DottedDivider() }
                            NoteView(note: note).retroScrollAnchor(note.id)
                        }
                        if game.isPlayersTurn && game.hintRevealed && game.hintNote == nil && game.isAnalyzing {
                            DottedDivider()
                            HStack(spacing: 8) {
                                PixelIcon(rows: Icons.watch, pixel: 2)
                                Text("The tutor is studying the position\u{2026}").font(Retro.chicago(12))
                            }
                        }
                        if game.isPlayersTurn && !game.hintRevealed {
                            DottedDivider()
                            Text("Stuck? Click Hint for a suggested move and an explanation.")
                                .font(Retro.chicago(12))
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .onChange(of: game.visibleNotes.last?.id) { id in
                // Bring the newest note (usually the hint) into view.
                if let id, !game.isReviewing { request = ScrollRequest(id: id) }
            }
            .onChange(of: game.reviewPly) { ply in
                if ply != nil {
                    request = ScrollRequest(id: "review-top")
                } else if let id = game.visibleNotes.last?.id {
                    request = ScrollRequest(id: id)
                }
            }

            Rectangle().fill(Retro.ink).frame(height: 1)

            if let record = game.reviewRecord {
                ReviewControls(record: record)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Button("Hint") { game.requestHint() }
                            .buttonStyle(RetroButtonStyle(isDefault: true))
                            .disabled(!game.canHint)
                        Button("Take Back") { game.undo() }
                            .buttonStyle(RetroButtonStyle())
                            .disabled(!game.canUndo)
                        Spacer(minLength: 4)
                        Button("Easier") { game.easier() }
                            .buttonStyle(RetroButtonStyle())
                            .disabled(game.level <= Difficulty.minLevel)
                    }
                    HStack {
                        RetroCheckbox(label: "Show hints automatically", isOn: $game.autoHints)
                        Spacer()
                        Button("Glossary\u{2026}") { game.openGlossary() }
                            .buttonStyle(.plain)
                            .font(Retro.chicago(12))
                            .underline()
                    }
                }
                .padding(12)
            }
        }
        .foregroundColor(Retro.ink)
    }
}

/// Review of a past move: the tutor's suggestion before it, and what it said about the move played.
struct ReviewNotes: View {
    let record: MoveRecord
    @EnvironmentObject private var game: GameModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                PixelIcon(rows: Icons.book, pixel: 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reviewing \(record.label)").font(Retro.chicago(14))
                    Text(subtitle).font(Retro.chicago(10)).foregroundColor(Retro.dimInk)
                }
            }

            if record.byPlayer {
                DottedDivider()
                if let suggestion = record.suggestion {
                    Text(suggestionLead).font(Retro.chicago(12))
                    NoteView(note: suggestion)
                } else {
                    Text("The tutor hadn't finished studying this position when the move was played, so there was no suggestion.")
                        .font(Retro.chicago(12))
                }
            }
            if let response = record.response {
                DottedDivider()
                Text(record.byPlayer ? "What the tutor said about your move:" : "Why the computer played it:")
                    .font(Retro.chicago(12))
                NoteView(note: response)
            }
            ForEach([record.opening, record.info].compactMap { $0 }) { note in
                DottedDivider()
                NoteView(note: note)
            }
        }
        .foregroundColor(Retro.ink)
    }

    private var subtitle: String {
        let who = record.byPlayer ? "Your move" : "The computer's move"
        return "\(who) (\(record.mover.name)). The board shows the position before it was played: dotted boxes mark the move played" + (record.suggestedMove != nil ? ", marching ants the tutor's suggestion." : ".")
    }

    private var suggestionLead: String {
        guard let suggested = record.suggestedMove else { return "Before this move, the tutor suggested:" }
        return suggested == record.move
            ? "Before this move, the tutor suggested exactly what you played:"
            : "Before this move, the tutor suggested \(record.before.san(suggested)) (you played \(record.san)):"
    }
}

/// Buttons under the Tutor window while reviewing: step through the moves or go back to the game.
struct ReviewControls: View {
    let record: MoveRecord
    @EnvironmentObject private var game: GameModel

    var body: some View {
        HStack(spacing: 10) {
            Button("\u{25C0}") { game.stepReview(by: -1) }
                .buttonStyle(RetroButtonStyle())
                .disabled(record.ply == 0)
            Button("\u{25B6}") { game.stepReview(by: 1) }
                .buttonStyle(RetroButtonStyle())
                .disabled(record.ply >= game.records.count - 1)
            Spacer(minLength: 4)
            Button("Back to Game") { game.endReview() }
                .buttonStyle(RetroButtonStyle(isDefault: true))
                .keyboardShortcut(.defaultAction)
        }
        .padding(12)
    }
}

struct NoteView: View {
    let note: TutorNote

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            PixelIcon(rows: Icons.forTone(note.tone, kind: note.kind), pixel: 2)
            VStack(alignment: .leading, spacing: 7) {
                Text(note.title.uppercased())
                    .font(Retro.chicago(10))
                    .foregroundColor(Retro.paper)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Retro.ink)
                GlossaryText(text: note.headline, font: Retro.chicago(12))

                ForEach(Array(note.warnings.enumerated()), id: \.offset) { _, warning in
                    HStack(alignment: .top, spacing: 6) {
                        Text("!")
                            .font(Retro.chicago(11))
                            .foregroundColor(Retro.paper)
                            .frame(width: 14, height: 14)
                            .background(Retro.ink)
                        GlossaryText(text: warning)
                    }
                }

                if let rule = note.rule {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("The Rule").font(Retro.chicago(12))
                        GlossaryText(text: rule)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(Rectangle().strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1])))
                }

                if !note.reasons.isEmpty {
                    if let label = whyLabel {
                        Text(label).font(Retro.chicago(12))
                    }
                    ForEach(Array(note.reasons.enumerated()), id: \.offset) { _, reason in
                        HStack(alignment: .top, spacing: 6) {
                            Text("\u{2022}").font(Retro.chicago(12))
                            GlossaryText(text: reason)
                        }
                    }
                }

                if let footer = note.footer {
                    Text(footer)
                        .font(Retro.chicago(10))
                        .foregroundColor(Color(white: 0.3))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .foregroundColor(Retro.ink)
    }

    private var whyLabel: String? {
        switch note.kind {
        case .hint: return "Why this move?"
        case .computer: return "Why did it play that?"
        case .opening: return "Key ideas"
        default: return nil
        }
    }
}

/// Scorebook in Monaco, two moves per line.
struct MoveListView: View {
    @EnvironmentObject private var game: GameModel
    @State private var request: ScrollRequest? = nil

    var body: some View {
        RetroScrollView(request: request, showsGrowBox: true) {
            VStack(alignment: .leading, spacing: 1) {
                if game.sanHistory.isEmpty {
                    Text("No moves yet.").font(Retro.chicago(10))
                }
                ForEach(game.movePairs, id: \.number) { pair in
                    HStack(spacing: 6) {
                        Text("\(pair.number).").frame(width: 30, alignment: .trailing)
                        cell(pair.white, ply: (pair.number - 1) * 2)
                        if let black = pair.black {
                            cell(black, ply: (pair.number - 1) * 2 + 1)
                        }
                        Spacer(minLength: 0)
                    }
                    .font(Retro.mono(10))
                    .retroScrollAnchor(pair.number)
                }
                if !game.sanHistory.isEmpty && !game.isReviewing {
                    Text("Click a move to review it.")
                        .font(Retro.chicago(10))
                        .foregroundColor(Retro.dimInk)
                        .padding(.top, 4)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: game.sanHistory.count) { _ in
            if let last = game.movePairs.last?.number { request = ScrollRequest(id: last) }
        }
        .foregroundColor(Retro.ink)
    }

    /// One move, clickable: shows that move's suggestion and reasoning. The selected move is inverted.
    private func cell(_ san: String, ply: Int) -> some View {
        let selected = game.reviewPly == ply
        return Button {
            if selected { game.endReview() } else { game.review(ply: ply) }
        } label: {
            Text(san)
                .padding(.horizontal, 3)
                .foregroundColor(selected ? Retro.paper : Retro.ink)
                .background(selected ? Retro.ink : Color.clear)
                .frame(width: 70, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
#endif
