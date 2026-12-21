//
//  ContentView.swift
//  rock_paper_scissor
//
//  Created by Abdallah Kamash on 25/11/2025.
//

import SwiftUI

// MARK: - Theme

extension Color {
    static let player = Color(red: 0.25, green: 0.9, blue: 1.0)
    static let cpu = Color(red: 1.0, green: 0.3, blue: 0.62)
    static let backdrop = Color(red: 0.02, green: 0.02, blue: 0.05)
}

extension Font {
    /// Heavy monospaced lettering that matches the dot-matrix display.
    static func arcade(_ style: Font.TextStyle, weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .monospaced, weight: weight)
    }
}

// MARK: - Screen

struct ContentView: View {
    @State private var game = GameModel()

    private var revealed: Bool {
        game.phase == .reveal || game.phase == .gameOver
    }

    private var inMatch: Bool {
        game.phase == .countdown || game.phase == .reveal
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 12) {
                scoreboard

                figureLabel("CPU", color: .cpu)
                DotFigureView(
                    mode: revealed ? .shape(game.computerMove) : .shuffle,
                    tint: .cpu,
                    shattered: revealed && game.outcome == .win,
                    sway: 1.7
                )
                .accessibilityElement()
                .accessibilityLabel(revealed ? "Computer threw \(game.computerMove.name)" : "Computer is choosing")

                display
                    .frame(height: 64)

                DotFigureView(
                    mode: .shape(game.selection),
                    tint: .player,
                    shattered: revealed && game.outcome == .lose
                )
                .contentShape(Rectangle())
                .gesture(swipe)
                .accessibilityElement()
                .accessibilityLabel("You are holding \(game.selection.name)")
                figureLabel("YOU · \(game.selection.name.uppercased())", color: .player)

                controls
                    .frame(height: 118)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .animation(.snappy(duration: 0.3), value: game.phase)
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

    // MARK: Pieces

    private var background: some View {
        ZStack {
            Color.backdrop
            RadialGradient(
                colors: [Color.cpu.opacity(0.16), .clear],
                center: .init(x: 0.5, y: 0.28), startRadius: 0, endRadius: 320
            )
            RadialGradient(
                colors: [Color.player.opacity(0.16), .clear],
                center: .init(x: 0.5, y: 0.68), startRadius: 0, endRadius: 320
            )
        }
        .ignoresSafeArea()
    }

    private var scoreboard: some View {
        HStack {
            scoreColumn("YOU", score: game.playerScore, color: .player, alignment: .leading)
            Spacer()
            VStack(spacing: 2) {
                Text(game.round == 0 ? "BEST OF 3" : "ROUND \(game.round)")
                    .font(.arcade(.headline))
                    .contentTransition(.numericText())
                Text("FIRST TO \(GameModel.winsNeeded)")
                    .font(.arcade(.caption2, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            scoreColumn("CPU", score: game.computerScore, color: .cpu, alignment: .trailing)
        }
        .tracking(2)
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(.white.opacity(0.05), in: .rect(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.1)))
    }

    private func scoreColumn(_ title: String, score: Int, color: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 8) {
            Text(title)
                .font(.arcade(.subheadline))
                .foregroundStyle(color)
            HStack(spacing: 8) {
                ForEach(0..<GameModel.winsNeeded, id: \.self) { i in
                    Circle()
                        .fill(i < score ? color : .white.opacity(0.12))
                        .frame(width: 12, height: 12)
                        .shadow(color: i < score ? color : .clear, radius: 5)
                }
            }
        }
        .animation(.bouncy, value: score)
        .accessibilityElement()
        .accessibilityLabel("\(title) score \(score)")
    }

    private func figureLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.arcade(.caption))
            .tracking(3)
            .foregroundStyle(color.opacity(0.8))
    }

    /// Dot-matrix readout between the two figures.
    private var display: some View {
        let (text, color): (String, Color) = switch game.phase {
        case .idle: ("VS", .white)
        case .countdown: ("\(game.count)", game.count == 1 ? .cpu : .white)
        case .reveal, .gameOver:
            switch game.outcome {
            case .win: ("WIN", .player)
            case .lose: ("LOSE", .cpu)
            default: ("DRAW", .white)
            }
        }
        return DotText(text: text, color: color)
            .id(text)
            .transition(.scale(scale: 1.6).combined(with: .opacity))
            .animation(.snappy(duration: 0.25), value: text)
    }

    @ViewBuilder
    private var controls: some View {
        if inMatch {
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    ForEach(Move.allCases) { move in
                        pickButton(move)
                    }
                }
                Text(game.phase == .reveal ? "LOCKED" : "SWIPE OR TAP · THROWS ON ZERO")
                    .font(.arcade(.caption2, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }
            .transition(.opacity)
        } else {
            VStack(spacing: 10) {
                if game.phase == .gameOver {
                    Text(game.playerWonMatch ? "YOU TAKE THE MATCH" : "CPU TAKES THE MATCH")
                        .font(.arcade(.subheadline))
                        .tracking(2)
                        .foregroundStyle(game.playerWonMatch ? Color.player : Color.cpu)
                }
                Button(action: game.start) {
                    Text(game.phase == .gameOver ? "PLAY AGAIN" : "PLAY")
                        .font(.arcade(.title2, weight: .black))
                        .tracking(6)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(Color.player, in: .rect(cornerRadius: 18))
                        .shadow(color: Color.player.opacity(0.6), radius: 14)
                }
                .buttonStyle(.plain)
            }
            .transition(.opacity)
        }
    }

    private func pickButton(_ move: Move) -> some View {
        let selected = game.selection == move
        return Button {
            game.select(move)
        } label: {
            VStack(spacing: 2) {
                DotFigureView(
                    mode: .shape(move),
                    tint: selected ? .player : .white.opacity(0.55),
                    stride: 3,
                    dotSize: 1.8,
                    sway: Double(move.rawValue)
                )
                .frame(height: 56)
                Text(move.name.uppercased())
                    .font(.arcade(.caption2))
                    .tracking(1)
                    .foregroundStyle(selected ? Color.player : .secondary)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(selected ? 0.1 : 0.04), in: .rect(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(selected ? Color.player : .white.opacity(0.1), lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(game.phase == .reveal)
        .accessibilityLabel(move.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
