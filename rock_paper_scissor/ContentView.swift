//
//  ContentView.swift
//  rock_paper_scissor
//
//  Created by Abdallah Kamash on 25/11/2025.
//

import SwiftUI
internal import Combine

struct ContentView: View {
    // MARK: - Game Data
    let moves = [(emoji: "🪨", name: "Rock"), (emoji: "📄", name: "Paper"), (emoji: "✂️", name: "Scissors")]

    // Game state
    @State private var playerScore = 0
    @State private var computerScore = 0
    @State private var round = 0
    @State private var isPlaying = false

    // current round choices
    @State private var computerChoice = Int.random(in: 0...2)
    @State private var playerChoice: Int? = nil

    // timer
    @State private var remainingSeconds = 3
    @State private var timerActive = false
    @State private var timerSubscription = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // alerts
    @State private var showGameOver = false
    @State private var winnerText = ""

    var body: some View {
        ZStack {
        VStack(spacing: 16) {
            // Leaderboard
            HStack {
                leaderboardView
            }
            .padding(.top)
            .padding(.horizontal)
            
            Spacer()
            
            // Current round info
            VStack(spacing: 8) {
                Text("Round \(round)")
                    .font(.headline)
                HStack(spacing: 12) {
                    VStack {
                        Text("You")
                            .font(.caption)
                        if let p = playerChoice {
                            Text(moves[p].emoji)
                                .font(.system(size: 48))
                        } else {
                            Text("—")
                                .font(.system(size: 36))
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    VStack {
                        Text("Computer")
                            .font(.caption)
                        if !timerActive || playerChoice != nil {
                            Text(moves[computerChoice].emoji)
                                .font(.system(size: 48))
                        } else {
                            Text("❓")
                                .font(.system(size: 48))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 40)
            }
            
            // Timer and Play button
            VStack(spacing: 12) {
                    Text("Time: \(remainingSeconds)")
                        .font(.title2.bold())
                        .foregroundColor(remainingSeconds <= 1 ? .red : .primary).opacity(isPlaying ? 1 : 0)
                
            }
            .padding(.top)
            
            Spacer()
            
            // Move buttons
            HStack(spacing: 18) {
                ForEach(0..<3) { idx in
                    Button(action: { playerSelected(idx) }) {
                        VStack {
                            Text(moves[idx].emoji)
                                .font(.system(size: 54))
                            Text(moves[idx].name)
                                .font(.caption)
                        }
                        .frame(minWidth: 90, minHeight: 90)
                        .background(moveButtonBackground(idx: idx))
                        .foregroundColor(moveButtonForeground(idx: idx))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(moveButtonBorder(idx: idx), lineWidth: 2)
                        )
                    }
                    .disabled(!isPlaying)
                }
            }
            .padding(.horizontal)
            
            Spacer()
        }
        .padding()
        .onReceive(timerSubscription) { _ in
            guard timerActive else { return }
            if remainingSeconds > 0 {
                remainingSeconds -= 1
                if remainingSeconds == 0 {
                    // timeout — pick random player choice and evaluate
                    let randomPick = Int.random(in: 0...2)
                    playerChoice = randomPick
                    evaluateRound()
                }
            }
        }
        .alert(winnerText, isPresented: $showGameOver) {
            Button("Play Again") { resetAll() }
        } message: {
            Text("Final Score — You: \(playerScore)  Computer: \(computerScore)")
        }
            if !isPlaying {
                Color.black.opacity(0.4).ignoresSafeArea()
                Button(action: startGame) {
                    VStack {
                        Text("Press to Play")
                        Text("Best of 3 wins").font(.subheadline)
                    }
                        .font(.title2.bold())
                        .padding(.vertical, 12)
                        .padding(.horizontal, 28)
                        .background(buttonBackground)
                        .foregroundColor(buttonForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(radius: 6)
                }
            }
        }
    }

    // MARK: - Views for styling
    private var leaderboardView: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading) {
                Text("Leaderboard")
                    .font(.caption.bold())
                Text("You: \(playerScore)")
                    .font(.title3.bold())
            }

            Spacer()

            VStack(alignment: .trailing) {
                Text("")
                    .font(.caption)
                Text("Computer: \(computerScore)")
                    .font(.title3.bold())
            }
        }
        .padding(.vertical)
        .padding(.horizontal, 40)
        .glassEffect()
    }

    // MARK: - Button style helpers
    private var buttonBackground: some View {
            return Color(.systemGray5).eraseToAnyView()
    }

    private var buttonForeground: Color {
        return .primary
    }

    private func moveButtonBackground(idx: Int) -> some View {
            return Color(.systemGray6).eraseToAnyView()
    }

    private func moveButtonForeground(idx: Int) -> Color {
        return .primary

    }

    private func moveButtonBorder(idx: Int) -> Color {
        return Color(.systemGray4)
    }

    private var leaderboardBackground: some View { Color(.systemGray5).eraseToAnyView()
    }

    // MARK: - Game flow
    func startGame() {
        resetRoundState()
        playerScore = 0
        computerScore = 0
        round = 0
        isPlaying = true
        prepareNextRound()
    }

    func prepareNextRound() {
        guard isPlaying else { return }
        // new computer choice
        computerChoice = Int.random(in: 0...2)
        playerChoice = nil
        remainingSeconds = 3
        timerActive = true
        round += 1
    }

    func playerSelected(_ idx: Int) {
        guard isPlaying else { return }
        // lock choice and evaluate
        playerChoice = idx
        evaluateRound()
    }

    func evaluateRound() {
        // stop timer
        timerActive = false

        let player = playerChoice ?? Int.random(in: 0...2)
        let computer = computerChoice

        // 0 rock, 1 paper, 2 scissors
        // player wins if (player - computer + 3) % 3 == 1
        let outcome = (player - computer + 3) % 3
        if outcome == 1 {
            playerScore += 1
        } else if outcome == 2 {
            computerScore += 1
        } // outcome == 0 is tie

        // check for game over (first to 3)
        if playerScore >= 3 || computerScore >= 3 || round >= 3 {
            // if someone reached 3 they win; otherwise best of 3 decide
            if playerScore > computerScore {
                winnerText = "You win! 🎉"
            } else if computerScore > playerScore {
                winnerText = "Computer wins 😢"
            } else {
                winnerText = "It's a tie!"
            }
            isPlaying = false
            showGameOver = true
            showGameOverDelayed()
            return
        }

        // continue next round after short delay so player sees result
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            prepareNextRound()
        }
    }

    func resetRoundState() {
        remainingSeconds = 3
        timerActive = false
    }

    func resetAll() {
        playerScore = 0
        computerScore = 0
        round = 0
        isPlaying = false
        playerChoice = nil
        computerChoice = Int.random(in: 0...2)
        remainingSeconds = 3
        timerActive = false
    }

    func showGameOverDelayed() {
        // small delay to allow UI to update before showing alert
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showGameOver = true
        }
    }
}

// MARK: - Helpers to erase view type in computed properties
private extension View {
    func eraseToAnyView() -> AnyView { AnyView(self) }
}

#Preview {
    ContentView()
}
