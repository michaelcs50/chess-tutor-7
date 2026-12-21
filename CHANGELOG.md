# Changelog

Version numbers for Chess Tutor, kept from the System 7 redesign onward. The version is also set
as `MARKETING_VERSION` in `project.yml`.

## 1.1.0 — 2026-12-21

**Sound**
- Original 8-bit sound effects, synthesized in code in the style of an early-90s Mac (22,254 Hz):
  move, capture, castling, check and promotion.
- A low warning "bonk" when the tutor grades your move a mistake or blunder.
- A jaunty victory tune when you checkmate the computer, plus short tunes for losing and drawing.
- **Game > Sound** (⌘S) turns sound on and off. The setting is saved.

**Animation**
- Pieces slide to their new squares. Knights hop in an arc, and when you castle the rook hops
  over the king.
- Captured pieces are cleared away with a System 7-style zoom-rect flash.

**Move review**
- Click any move in the Moves window to review it. The board shows the position before the move,
  with the move played and the tutor's suggestion marked. The Tutor window shows the suggestion
  and its reasons, and the feedback on the move or the explanation of the computer's move.
- ◀ ▶ step through the game, and Back to Game returns to play.

## 1.0.0 — 2026-12-20

The first official version.
- System 7 look: pinstriped windows you can drag, pull-down menus, System 7 scroll bars,
  dithered patterns and 1-bit pixel-art pieces.
- Chicago type throughout (ChicagoFLF, public domain).
- Glossary of about 40 chess terms, linked from the tutor's text.
- Opening lessons: 16 named openings taught move by move, with a reason for every book move.

## Pre-release

The original build: tutor hints with rules and reasons, a difficulty level that goes up after
each game, and an early-Mac look. No version number.
