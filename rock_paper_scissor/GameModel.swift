//
//  GameModel.swift
//  rock_paper_scissor
//

import SwiftUI

enum Outcome {
    case win, lose, draw
}

enum Move: Int, CaseIterable, Identifiable {
    case rock, paper, scissors

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .rock: "Rock"
        case .paper: "Paper"
        case .scissors: "Scissors"
        }
    }

    var next: Move { Move(rawValue: (rawValue + 1) % 3)! }
    var previous: Move { Move(rawValue: (rawValue + 2) % 3)! }

    /// Result for the player throwing `self` against `other`.
    func outcome(against other: Move) -> Outcome {
        switch (rawValue - other.rawValue + 3) % 3 {
        case 1: .win
        case 2: .lose
        default: .draw
        }
    }
}

/// Runs a best-of-3 match: both sides throw when the countdown hits zero.
@Observable
final class GameModel {
    enum Phase {
        case idle, countdown, reveal, gameOver
    }

    static let winsNeeded = 2
    static let tick: Duration = .milliseconds(800)
    static let revealTime: Duration = .milliseconds(1900)

    private(set) var phase: Phase = .idle
    private(set) var playerScore = 0
    private(set) var computerScore = 0
    private(set) var round = 0
    private(set) var count = 3
    private(set) var computerMove: Move = .rock
    private(set) var outcome: Outcome?
    /// The figure the player is holding; it is thrown when the countdown ends.
    private(set) var selection: Move = .rock

    private var loop: Task<Void, Never>?

    var playerWonMatch: Bool { playerScore > computerScore }

    func select(_ move: Move) {
        // the throw is locked while a round is being revealed
        guard phase != .reveal else { return }
        selection = move
    }

    func start() {
        loop?.cancel()
        playerScore = 0
        computerScore = 0
        round = 0
        outcome = nil
        loop = Task { await run() }
    }

    private func run() async {
        while true {
            round += 1
            outcome = nil
            computerMove = Move.allCases.randomElement()!
            phase = .countdown

            for remaining in stride(from: 3, through: 1, by: -1) {
                count = remaining
                try? await Task.sleep(for: Self.tick)
                if Task.isCancelled { return }
            }

            let result = selection.outcome(against: computerMove)
            outcome = result
            switch result {
            case .win: playerScore += 1
            case .lose: computerScore += 1
            case .draw: break // tied rounds are replayed
            }
            phase = .reveal

            try? await Task.sleep(for: Self.revealTime)
            if Task.isCancelled { return }

            if playerScore >= Self.winsNeeded || computerScore >= Self.winsNeeded {
                phase = .gameOver
                return
            }
        }
    }
}
