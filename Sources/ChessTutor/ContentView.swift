#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The whole System 7 "desktop": menu bar, gray dithered background, the Board, Tutor and
/// Moves windows, plus floating Glossary, Lessons and Rules windows you can drag around.
struct ContentView: View {
    @EnvironmentObject private var game: GameModel
    @State private var openMenu: String? = nil
    @State private var menuFrames: [String: CGRect] = [:]
    @State private var glossaryOffset = CGSize(width: 140, height: -30)
    @State private var openingsOffset = CGSize(width: -80, height: 0)
    @State private var rulesOffset = CGSize(width: 60, height: 30)

    private let space = "desktop"

    var body: some View {
        ZStack(alignment: .topLeading) {
            Retro.ink.ignoresSafeArea()

            VStack(spacing: 0) {
                RetroMenuBar(leading: leadingMenus, trailing: trailingMenus, openMenu: $openMenu, coordinateSpace: space)
                ZStack {
                    PatternFill(pattern: .gray50)
                    GeometryReader { geo in
                        layout(for: geo.size)
                    }
                    floatingWindows
                }
            }
            // Rounded screen corners, like a compact Mac's CRT.
            .clipShape(RoundedRectangle(cornerRadius: 8))

            if let id = openMenu, let menu = (leadingMenus + trailingMenus).first(where: { $0.id == id }),
               let frame = menuFrames[id] {
                // Clicking anywhere below the menu bar closes the menu (the bar itself stays live,
                // so sliding onto another title switches menus).
                Color.white.opacity(0.001)
                    .padding(.top, 20)
                    .onTapGesture { openMenu = nil }
                let alignRight = trailingMenus.contains { $0.id == id }
                RetroMenuDropdown(menu: menu) { openMenu = nil }
                    .alignmentGuide(.leading) { d in
                        alignRight ? -(frame.maxX - d.width) : -max(0, frame.minX)
                    }
                    .alignmentGuide(.top) { _ in -frame.maxY }
                    .id(id)
            }

            if let promo = game.pendingPromotion {
                PromotionDialog(color: game.playerColor) { kind in
                    game.promote(to: kind)
                } onCancel: {
                    game.cancelPromotion()
                }
                .id(promo.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let alert = game.alert {
                RetroAlertView(model: alert) { game.alert = nil }
                    .id(alert.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .coordinateSpace(name: space)
        .onPreferenceChange(MenuTitleFramesKey.self) { menuFrames = $0 }
        .foregroundColor(Retro.ink)
    }

    // MARK: Windows

    @ViewBuilder
    private var floatingWindows: some View {
        // The active floating window is drawn on top, as on a real desktop.
        let all: [WindowID] = [.rules, .openings, .glossary]
        let order = all.filter { $0 != game.activeWindow } + all.filter { $0 == game.activeWindow }
        ZStack {
            ForEach(order, id: \.self) { id in
                switch id {
                case .glossary where game.showGlossary:
                    GlossaryWindow(offset: $glossaryOffset)
                case .openings where game.showOpenings:
                    OpeningsWindow(offset: $openingsOffset)
                case .rules where game.showRules:
                    RulesWindow(offset: $rulesOffset)
                default:
                    EmptyView()
                }
            }
        }
    }

    @ViewBuilder
    private func layout(for size: CGSize) -> some View {
        let margin: CGFloat = 16
        if size.width >= 760 && size.width > size.height * 1.05 {
            // Desktop: board on the left, tutor and moves on the right.
            let chrome: CGFloat = 20 + 16 + 70 // title bar, board padding, status bar
            let boardSide = max(240, min(size.height - 2 * margin - chrome, size.width * 0.56))
            HStack(alignment: .top, spacing: 18) {
                boardWindow(side: boardSide)
                VStack(spacing: 18) {
                    tutorWindow.frame(maxHeight: .infinity)
                    if !game.tutorZoomed {
                        movesWindow.frame(height: 140)
                    }
                }
                .frame(minWidth: 300, maxWidth: 540)
            }
            .padding(margin)
            .frame(width: size.width, height: size.height, alignment: .top)
        } else {
            // Portrait / compact: stack the windows and scroll.
            ScrollView {
                VStack(spacing: 16) {
                    boardWindow(side: max(200, min(size.width - 2 * margin - 20, 620)))
                    tutorWindow.frame(height: game.tutorZoomed ? 720 : 480)
                    movesWindow.frame(height: 130)
                }
                .padding(margin)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func boardWindow(side: CGFloat) -> some View {
        RetroWindow(title: "Chess Board", isActive: game.activeWindow == .board,
                    onActivate: { game.activate(.board) }) {
            BoardWindowContent(side: side)
        }
        .fixedSize()
    }

    private var tutorWindow: some View {
        RetroWindow(title: "Tutor", isActive: game.activeWindow == .tutor,
                    onZoom: { game.tutorZoomed.toggle() },
                    onActivate: { game.activate(.tutor) }) {
            TutorPanel()
        }
    }

    private var movesWindow: some View {
        RetroWindow(title: "Moves", isActive: game.activeWindow == .moves,
                    onActivate: { game.activate(.moves) }) {
            MoveListView()
        }
    }

    // MARK: Menus

    private var leadingMenus: [RetroMenu] {
        [
            RetroMenu(id: "app", icon: Icons.pawn, items: [
                RetroMenuItem(title: "About Chess Tutor\u{2026}") { game.showAbout() },
                .separator,
                RetroMenuItem(title: "Chess Rules\u{2026}") { game.openRules() },
                RetroMenuItem(title: "Glossary\u{2026}") { game.openGlossary() },
            ]),
            RetroMenu(id: "game", title: "Game", items: [
                RetroMenuItem(title: "New Game", shortcut: "\u{2318}N") { game.newGame() },
                RetroMenuItem(title: "New Game as White") { game.newGame(as: .white) },
                RetroMenuItem(title: "New Game as Black") { game.newGame(as: .black) },
                .separator,
                RetroMenuItem(title: "Take Back Move", shortcut: "\u{2318}Z", isEnabled: game.canUndo) { game.undo() },
                RetroMenuItem(title: "Resign\u{2026}", isEnabled: !game.isOver) { game.confirmResign() },
                .separator,
                RetroMenuItem(title: "Sound", shortcut: "\u{2318}S", isChecked: game.soundOn) { game.toggleSound() },
            ]),
            RetroMenu(id: "level", title: "Level", items: levelItems + [
                    .separator,
                    RetroMenuItem(title: "Easier", shortcut: "\u{2318}-", isEnabled: game.level > Difficulty.minLevel) { game.easier() },
                    RetroMenuItem(title: "Harder", shortcut: "\u{2318}=", isEnabled: game.level < Difficulty.maxLevel) { game.harder() },
                ]),
            RetroMenu(id: "lessons", title: "Lessons", items: lessonMenuItems),
            RetroMenu(id: "tutor", title: "Tutor", items: [
                RetroMenuItem(title: "Show Hint", isEnabled: game.canHint) { game.requestHint() },
                RetroMenuItem(title: "Automatic Hints", isChecked: game.autoHints) { game.autoHints.toggle() },
                .separator,
                RetroMenuItem(title: "Glossary\u{2026}") { game.openGlossary() },
                RetroMenuItem(title: "Chess Rules\u{2026}") { game.openRules() },
            ]),
        ]
    }

    private var levelItems: [RetroMenuItem] {
        var items: [RetroMenuItem] = []
        for l in Difficulty.minLevel...Difficulty.maxLevel {
            let item = RetroMenuItem(title: "Level \(l) \u{2014} \(Difficulty.name(l))", isChecked: l == game.level) {
                game.setLevel(l)
            }
            items.append(item)
        }
        return items
    }

    private var lessonMenuItems: [RetroMenuItem] {
        var items: [RetroMenuItem] = []
        items.append(RetroMenuItem(title: "Opening Lessons\u{2026}") { game.openOpenings() })
        items.append(.separator)
        items.append(RetroMenuItem(title: "For White:", isEnabled: false))
        items.append(contentsOf: lessonItems(.white))
        items.append(.separator)
        items.append(RetroMenuItem(title: "For Black:", isEnabled: false))
        items.append(contentsOf: lessonItems(.black))
        return items
    }

    private func lessonItems(_ side: PieceColor) -> [RetroMenuItem] {
        OpeningBook.lessons.filter { $0.side == side }.map { lesson in
            RetroMenuItem(title: "   " + lesson.name, isChecked: game.practice?.id == lesson.id) { game.startLesson(lesson) }
        }
    }

    private var trailingMenus: [RetroMenu] {
        [
            // System 7's Balloon Help menu.
            RetroMenu(id: "help", icon: Icons.balloon, items: [
                RetroMenuItem(title: "About Balloon Help\u{2026}") {
                    game.alert = RetroAlertModel(
                        icon: Icons.note, title: "Getting help",
                        message: "Underlined words in the Tutor window are chess terms. Click one to see its definition in the Glossary.\n\nThe Lessons menu teaches openings move by move, and Chess Rules explains how every piece moves.",
                        buttons: [RetroAlertButton(label: "OK", isDefault: true)])
                },
                .separator,
                RetroMenuItem(title: "Glossary\u{2026}") { game.openGlossary() },
                RetroMenuItem(title: "Chess Rules\u{2026}") { game.openRules() },
                RetroMenuItem(title: "Opening Lessons\u{2026}") { game.openOpenings() },
            ]),
            // System 7's application menu, at the right end of the bar.
            RetroMenu(id: "application", icon: Icons.knight, items: [
                RetroMenuItem(title: "Chess Tutor", isChecked: true),
                .separator,
                RetroMenuItem(title: "Level \(game.level): \(game.levelName)", isEnabled: false),
                RetroMenuItem(title: "Games: \(game.gamesCompleted)  (W \(game.wins) / L \(game.losses) / D \(game.draws))", isEnabled: false),
            ]),
        ]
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

// MARK: - Promotion dialog

struct PromotionDialog: View {
    let color: PieceColor
    let onChoose: (PieceKind) -> Void
    let onCancel: () -> Void

    var body: some View {
        RetroDialogFrame {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    PixelIcon(rows: Icons.note, pixel: 2)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Promote your pawn").font(Retro.chicago(12))
                        Text("Your pawn reached the last rank! Choose what it becomes. A queen is almost always best.")
                            .font(Retro.chicago(12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 10) {
                    ForEach([PieceKind.queen, .rook, .bishop, .knight], id: \.self) { kind in
                        Button {
                            onChoose(kind)
                        } label: {
                            VStack(spacing: 2) {
                                PixelPiece(piece: Piece(kind, color), size: 36)
                                Text(kind.capitalizedName).font(Retro.chicago(12))
                            }
                            .padding(.vertical, 4)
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
            .frame(maxWidth: 460)
        }
    }
}
#endif
