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
            .onChange(of: game.visibleNotes.last?.id) { id in
                // Bring the newest note (usually the hint) into view.
                if let id { request = ScrollRequest(id: id) }
            }

            Rectangle().fill(Retro.ink).frame(height: 1)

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
        .foregroundColor(Retro.ink)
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
                        Text(pair.white).frame(width: 70, alignment: .leading)
                        Text(pair.black ?? "").frame(width: 70, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .font(Retro.mono(10))
                    .retroScrollAnchor(pair.number)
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
}
#endif
