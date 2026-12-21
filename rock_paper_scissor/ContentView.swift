//
//  ContentView.swift
//  rock_paper_scissor
//
//  Created by Abdallah Kamash on 25/11/2025.
//

import SwiftUI

// MARK: - Theme

/// Three flat colours. The whole sheet flips when a round is decided:
/// paper when you win, red when you lose.
private struct Palette: Equatable {
    var ground: Color
    var ink: Color
    var rival: Color

    static let night = Color(red: 0.055, green: 0.055, blue: 0.06)
    static let paper = Color(red: 0.95, green: 0.93, blue: 0.88)
    static let red = Color(red: 1.0, green: 0.23, blue: 0.12)

    static let base = Palette(ground: night, ink: paper, rival: red)
    static let won = Palette(ground: paper, ink: night, rival: red)
    static let lost = Palette(ground: red, ink: night, rival: night)
}

private extension Font {
    static func grotesk(_ size: CGFloat, bold: Bool = true, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "HelveticaNeue-Bold" : "HelveticaNeue-Medium", size: size, relativeTo: style)
    }
}

// MARK: - Screen

struct ContentView: View {
    @State private var game = GameModel()

    private let margin: CGFloat = 20

    private var revealed: Bool {
        game.phase == .reveal || game.phase == .gameOver
    }

    private var inMatch: Bool {
        game.phase == .countdown || game.phase == .reveal
    }

    private var palette: Palette {
        guard revealed else { return .base }
        switch game.outcome {
        case .win: return .won
        case .lose: return .lost
        default: return .base
        }
    }

    var body: some View {
        let p = palette
        VStack(alignment: .leading, spacing: 0) {
            rule(p, weight: 4)
            header
            rule(p)
            scores(p)
            rule(p)
            arena(p)
            rule(p)
            headline
            rule(p)
            controls(p)
                .frame(height: 116)
            rule(p)
            footnote
        }
        .padding(.horizontal, margin)
        .padding(.vertical, 8)
        .foregroundStyle(p.ink)
        .background(p.ground.ignoresSafeArea())
        .animation(.easeOut(duration: 0.18), value: p)
        #if os(iOS)
        .statusBarHidden()
        #endif
        .sensoryFeedback(.impact(weight: .light), trigger: game.count)
        .sensoryFeedback(.impact(weight: .heavy), trigger: game.round)
        .sensoryFeedback(trigger: game.outcome) { _, new in
            switch new {
            case .win: .success
            case .lose: .error
            case .draw: .warning
            case nil: nil
            }
        }
    }

    // MARK: Grid pieces

    /// Tightens letter-spacing everywhere except after the last glyph.
    /// Negative tracking on the final character shrinks the text's bounds
    /// and cuts its right edge off.
    private func tight(_ string: String, _ kern: CGFloat) -> AttributedString {
        var text = AttributedString(string)
        text.kern = kern
        if let last = text.characters.indices.last {
            text[last...].kern = 0
        }
        return text
    }

    private func rule(_ p: Palette, weight: CGFloat = 1) -> some View {
        Rectangle().fill(p.ink).frame(height: weight)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Rock Paper Scissors")
            Spacer()
            Text("Best of three")
        }
        .font(.grotesk(13, relativeTo: .footnote))
        .padding(.vertical, 9)
    }

    private func scores(_ p: Palette) -> some View {
        HStack(alignment: .top, spacing: 0) {
            stat("You", "\(game.playerScore)", color: p.ink)
            stat("Computer", "\(game.computerScore)", color: p.rival)
            stat("Round", String(format: "%02d", max(game.round, 1)), color: p.ink)
        }
        .padding(.top, 9)
        .padding(.bottom, 2)
    }

    private func stat(_ label: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: -4) {
            Text(label)
                .font(.grotesk(13, bold: false, relativeTo: .footnote))
            Text(tight(value, -3))
                .font(.custom("HelveticaNeue-Bold", fixedSize: 64))
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func arena(_ p: Palette) -> some View {
        HStack(spacing: 0) {
            figureCell("You", detail: game.phase == .idle ? "?" : game.selection.name) {
                FigureView(
                    // loose dots on the start screen; they form your pick once you press Play
                    mode: game.phase == .idle ? .scattered : .shape(game.selection),
                    tint: p.ink,
                    shattered: revealed && game.outcome == .lose
                )
                .contentShape(Rectangle())
                .gesture(swipe)
            }
            .padding(.trailing, 12)
            .accessibilityLabel("You are holding \(game.selection.name)")

            Rectangle().fill(p.ink).frame(width: 1)

            figureCell("Computer", detail: revealed ? game.computerMove.name : "?") {
                FigureView(
                    mode: revealed ? .shape(game.computerMove) : .scattered,
                    tint: p.rival,
                    shattered: revealed && game.outcome == .win,
                    sway: 1.7
                )
            }
            .padding(.leading, 12)
            .accessibilityLabel(revealed ? "Computer threw \(game.computerMove.name)" : "Computer is choosing")
        }
    }

    private func figureCell(_ label: String, detail: String, @ViewBuilder figure: () -> some View) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                Spacer()
                Text(detail)
            }
            .font(.grotesk(13, bold: false, relativeTo: .footnote))
            .padding(.top, 9)
            figure()
        }
        .accessibilityElement(children: .ignore)
    }

    /// One oversized word that carries the state of the game.
    private var headline: some View {
        let word = switch game.phase {
        case .idle: "Ready?"
        case .countdown: "\(game.count)"
        case .reveal:
            switch game.outcome {
            case .win: "Win."
            case .lose: "Lose."
            default: "Draw."
            }
        case .gameOver: game.playerWonMatch ? "You won." : "You lost."
        }
        // The word sits in an overlay so the push transition is clipped to
        // this row and never slides over the rules above and below.
        return Color.clear
            .frame(height: 124)
            .overlay(alignment: .leading) {
                Text(tight(word, -7))
                    .font(.custom("HelveticaNeue-Bold", fixedSize: 128))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .id(word)
                    .transition(.push(from: .bottom))
            }
            .clipped()
            .animation(.snappy(duration: 0.22), value: word)
    }

    @ViewBuilder
    private func controls(_ p: Palette) -> some View {
        if inMatch {
            HStack(spacing: 0) {
                ForEach(Move.allCases) { move in
                    if move != .rock {
                        Rectangle().fill(p.ink).frame(width: 1)
                    }
                    pickCell(move, p)
                }
            }
        } else {
            Button(action: game.start) {
                HStack(alignment: .firstTextBaseline) {
                    Text(game.phase == .gameOver ? "Again" : "Play")
                    Spacer()
                    Text("→")
                }
                .font(.custom("HelveticaNeue-Bold", fixedSize: 56))
                .tracking(-2)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(p.ground)
                .background(p.ink)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 8)
        }
    }

    private func pickCell(_ move: Move, _ p: Palette) -> some View {
        let selected = game.selection == move
        return Button {
            game.select(move)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(String(format: "%02d", move.rawValue + 1))
                    .font(.grotesk(13, bold: false, relativeTo: .footnote))
                FigureView(
                    mode: .shape(move),
                    tint: selected ? p.ground : p.ink,
                    stride: 3,
                    dotSize: 3,
                    sway: Double(move.rawValue)
                )
                Text(move.name)
                    .font(.grotesk(17, relativeTo: .body))
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(selected ? p.ground : p.ink)
            .background(selected ? p.ink : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(game.phase == .reveal)
        .accessibilityLabel(move.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var footnote: some View {
        let text = switch game.phase {
        case .idle: "Press play. First to two wins."
        case .countdown: "Swipe or tap to switch. You throw on zero."
        case .reveal: "Locked."
        case .gameOver: "Final score \(game.playerScore)–\(game.computerScore)."
        }
        return Text(text)
            .font(.grotesk(13, bold: false, relativeTo: .footnote))
            .padding(.top, 9)
    }

    /// Swipe across your figure to cycle rock → paper → scissors.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                if value.translation.width < -24 {
                    game.select(game.selection.next)
                } else if value.translation.width > 24 {
                    game.select(game.selection.previous)
                }
            }
    }
}

#Preview {
    ContentView()
}
