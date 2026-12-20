#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The tutor's dialog box: feedback on your move, the computer's move explained,
/// and a hint for your next move with the rule behind it and the reasons for it.
struct TutorPanel: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(game.visibleNotes.enumerated()), id: \.element.id) { index, note in
                            if index > 0 { DottedDivider() }
                            NoteView(note: note).id(note.id)
                        }
                        if game.isPlayersTurn && game.hintRevealed && game.hintNote == nil && game.isAnalyzing {
                            DottedDivider()
                            HStack(spacing: 8) {
                                PixelIcon(rows: Icons.watch, pixel: 2)
                                Text("The tutor is studying the position\u{2026}").font(Retro.body(12))
                            }
                        }
                        if game.isPlayersTurn && !game.hintRevealed {
                            DottedDivider()
                            Text("Stuck? Click Hint for a suggested move and an explanation.")
                                .font(Retro.body(12))
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: game.visibleNotes.last?.id) { id in
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .top) }
                }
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
                    Text("Games: \(game.gamesCompleted)").font(Retro.body(11))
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
            PixelIcon(rows: Icons.forTone(note.tone), pixel: 2)
            VStack(alignment: .leading, spacing: 7) {
                Text(note.title.uppercased())
                    .font(Retro.title(10))
                    .foregroundColor(Retro.paper)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Retro.ink)
                Text(note.headline)
                    .font(Retro.title(13))
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(Array(note.warnings.enumerated()), id: \.offset) { _, warning in
                    HStack(alignment: .top, spacing: 6) {
                        Text("!")
                            .font(Retro.title(11))
                            .foregroundColor(Retro.paper)
                            .frame(width: 14, height: 14)
                            .background(Retro.ink)
                        Text(warning)
                            .font(Retro.title(12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let rule = note.rule {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("The Rule").font(Retro.title(11))
                        Text(rule)
                            .font(Retro.body(12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(Rectangle().strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                }

                if !note.reasons.isEmpty {
                    if note.kind == .hint || note.kind == .computer {
                        Text(note.kind == .hint ? "Why this move?" : "Why did it play that?")
                            .font(Retro.title(11))
                    }
                    ForEach(Array(note.reasons.enumerated()), id: \.offset) { _, reason in
                        HStack(alignment: .top, spacing: 6) {
                            Text("\u{2022}").font(Retro.body(12))
                            Text(reason)
                                .font(Retro.body(12))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if let footer = note.footer {
                    Text(footer)
                        .font(Retro.body(11))
                        .foregroundColor(Color(white: 0.3))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .foregroundColor(Retro.ink)
    }
}

struct DottedDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(height: 1)
            .overlay(
                GeometryReader { geo in
                    Path { p in
                        p.move(to: .zero)
                        p.addLine(to: CGPoint(x: geo.size.width, y: 0))
                    }
                    .stroke(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
                }
            )
    }
}

/// Scorebook in Monaco, two moves per line.
struct MoveListView: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    if game.sanHistory.isEmpty {
                        Text("No moves yet.").font(Retro.body(11))
                    }
                    ForEach(game.movePairs, id: \.number) { pair in
                        HStack(spacing: 6) {
                            Text("\(pair.number).").frame(width: 30, alignment: .trailing)
                            Text(pair.white).frame(width: 70, alignment: .leading)
                            Text(pair.black ?? "").frame(width: 70, alignment: .leading)
                            Spacer(minLength: 0)
                        }
                        .font(Retro.mono(11))
                        .id(pair.number)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: game.sanHistory.count) { _ in
                if let last = game.movePairs.last?.number { proxy.scrollTo(last, anchor: .bottom) }
            }
        }
        .foregroundColor(Retro.ink)
    }
}
#endif
