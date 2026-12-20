#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The whole "desktop": menu bar, gray dithered background, and the three windows.
struct ContentView: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        ZStack {
            Retro.ink.ignoresSafeArea()

            VStack(spacing: 0) {
                RetroMenuBar()
                ZStack {
                    PatternFill(pattern: .gray50)
                    GeometryReader { geo in
                        layout(for: geo.size)
                    }
                }
            }
            // Rounded screen corners, like an old compact Mac's CRT.
            .clipShape(RoundedRectangle(cornerRadius: 8))

            if let promo = game.pendingPromotion {
                PromotionDialog(color: game.playerColor) { kind in
                    game.promote(to: kind)
                } onCancel: {
                    game.cancelPromotion()
                }
                .id(promo.id)
            }

            if game.showRules {
                RulesWindow { game.showRules = false }
            }

            if let alert = game.alert {
                RetroAlertView(model: alert) { game.alert = nil }
                    .id(alert.id)
            }
        }
        .foregroundColor(Retro.ink)
    }

    @ViewBuilder
    private func layout(for size: CGSize) -> some View {
        let margin: CGFloat = 16
        if size.width >= 760 && size.width > size.height * 1.05 {
            // Desktop: board on the left, tutor + moves on the right.
            let chrome: CGFloat = 20 + 16 + 52 // title bar, board padding, status bar
            let boardSide = max(240, min(size.height - 2 * margin - chrome, size.width * 0.56))
            HStack(alignment: .top, spacing: 18) {
                RetroWindow(title: "Chess Board") {
                    BoardWindowContent(side: boardSide)
                }
                .fixedSize()
                VStack(spacing: 18) {
                    RetroWindow(title: "Tutor") { TutorPanel() }
                        .frame(maxHeight: .infinity)
                    RetroWindow(title: "Moves") { MoveListView() }
                        .frame(height: 140)
                }
                .frame(minWidth: 300, maxWidth: 520)
            }
            .padding(margin)
            .frame(width: size.width, height: size.height, alignment: .top)
        } else {
            // Portrait / compact: stack the windows and scroll.
            ScrollView {
                VStack(spacing: 16) {
                    RetroWindow(title: "Chess Board") {
                        BoardWindowContent(side: max(200, min(size.width - 2 * margin - 20, 620)))
                    }
                    .fixedSize()
                    RetroWindow(title: "Tutor") { TutorPanel() }
                        .frame(height: 480)
                    RetroWindow(title: "Moves") { MoveListView() }
                        .frame(height: 130)
                }
                .padding(margin)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct BoardWindowContent: View {
    let side: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            BoardView()
                .frame(width: side, height: side)
                .padding(8)
            Rectangle().fill(Retro.ink).frame(height: 1)
            BoardStatusBar()
                .frame(width: side + 16)
        }
    }
}

// MARK: - Menu bar

struct RetroMenuBar: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        HStack(spacing: 20) {
            Menu {
                Button("About Chess Tutor\u{2026}") { game.showAbout() }
                Button("Chess Rules\u{2026}") { game.showRules = true }
            } label: {
                PixelIcon(rows: Icons.pawn, pixel: 1.5)
            }

            Menu {
                Button("New Game") { game.newGame() }
                Button("New Game as White") { game.newGame(as: .white) }
                Button("New Game as Black") { game.newGame(as: .black) }
                Divider()
                Button("Take Back Move") { game.undo() }.disabled(!game.canUndo)
                Button("Resign\u{2026}") { game.confirmResign() }.disabled(game.isOver)
            } label: {
                menuTitle("Game")
            }

            Menu {
                ForEach(Difficulty.minLevel...Difficulty.maxLevel, id: \.self) { l in
                    Button {
                        game.setLevel(l)
                    } label: {
                        Text("\(l == game.level ? "\u{2713} " : "    ")Level \(l) \u{2014} \(Difficulty.name(l))")
                    }
                }
                Divider()
                Button("Easier") { game.easier() }.disabled(game.level <= Difficulty.minLevel)
                Button("Harder") { game.harder() }.disabled(game.level >= Difficulty.maxLevel)
            } label: {
                menuTitle("Level")
            }

            Menu {
                Button("Show Hint") { game.requestHint() }.disabled(!game.canHint)
                Toggle("Automatic Hints", isOn: $game.autoHints)
                Divider()
                Button("Chess Rules\u{2026}") { game.showRules = true }
            } label: {
                menuTitle("Tutor")
            }

            Spacer()

            Text("Level \(game.level) \u{00B7} \(game.levelName)")
                .font(Retro.title(12))
        }
        .retroMenuStyle()
        .foregroundColor(Retro.ink)
        .padding(.horizontal, 14)
        .frame(height: 22)
        .background(Retro.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Retro.ink).frame(height: 1)
        }
    }

    private func menuTitle(_ s: String) -> some View {
        Text(s).font(Retro.title(12)).foregroundColor(Retro.ink)
    }
}

private extension View {
    @ViewBuilder
    func retroMenuStyle() -> some View {
        #if os(macOS)
        self.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        #else
        self.menuIndicator(.hidden)
        #endif
    }
}

// MARK: - Dialogs & windows

struct PromotionDialog: View {
    let color: PieceColor
    let onChoose: (PieceKind) -> Void
    let onCancel: () -> Void

    var body: some View {
        RetroDialogFrame {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    PixelIcon(rows: Icons.knight, pixel: 2)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Promote your pawn").font(Retro.title(13))
                        Text("Your pawn reached the last rank! Choose what it becomes. A queen is almost always best.")
                            .font(Retro.body(12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 10) {
                    ForEach([PieceKind.queen, .rook, .bishop, .knight], id: \.self) { kind in
                        Button {
                            onChoose(kind)
                        } label: {
                            VStack(spacing: 2) {
                                PieceGlyph(piece: Piece(kind, color), size: 34).frame(width: 34, height: 34)
                                Text(kind.capitalizedName).font(Retro.body(11))
                            }
                        }
                        .buttonStyle(RetroButtonStyle(isDefault: kind == .queen))
                        .keyboardShortcut(kind == .queen ? .defaultAction : nil)
                    }
                }
                HStack {
                    Spacer()
                    Button("Cancel", action: onCancel)
                        .buttonStyle(RetroButtonStyle())
                        .keyboardShortcut(.cancelAction)
                }
            }
            .foregroundColor(Retro.ink)
            .frame(maxWidth: 440)
        }
    }
}

struct RulesWindow: View {
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.white.opacity(0.001).ignoresSafeArea().onTapGesture(perform: onClose)
            RetroWindow(title: "Chess Rules", onClose: onClose) {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(Tutor.ruleBook.enumerated()), id: \.offset) { _, section in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(section.title).font(Retro.title(12))
                                    Text(section.body)
                                        .font(Retro.body(12))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Rectangle().fill(Retro.ink).frame(height: 1)
                    HStack {
                        Spacer()
                        Button("OK", action: onClose)
                            .buttonStyle(RetroButtonStyle(isDefault: true))
                            .keyboardShortcut(.defaultAction)
                    }
                    .padding(10)
                }
                .foregroundColor(Retro.ink)
            }
            .frame(maxWidth: 540, maxHeight: 560)
            .padding(24)
        }
    }
}
#endif
