//
//  rock_paper_scissorTests.swift
//  rock_paper_scissorTests
//
//  Created by Abdallah Kamash on 25/11/2025.
//

import Testing
@testable import rock_paper_scissor

@MainActor
struct rock_paper_scissorTests {

    @Test func eachMoveBeatsExactlyOneOther() {
        #expect(Move.rock.outcome(against: .scissors) == .win)
        #expect(Move.paper.outcome(against: .rock) == .win)
        #expect(Move.scissors.outcome(against: .paper) == .win)

        #expect(Move.scissors.outcome(against: .rock) == .lose)
        #expect(Move.rock.outcome(against: .paper) == .lose)
        #expect(Move.paper.outcome(against: .scissors) == .lose)
    }

    @Test func sameMoveIsADraw() {
        for move in Move.allCases {
            #expect(move.outcome(against: move) == .draw)
        }
    }

    @Test func cyclingVisitsAllMoves() {
        for move in Move.allCases {
            #expect(move.next.previous == move)
            #expect(move.next.next.next == move)
        }
    }

    @Test func everyFigureHasTheSameDotCount() {
        for move in Move.allCases {
            #expect(DotShapes.points(move, t: 0).count == DotShapes.count)
        }
        #expect(DotShapes.shuffle(t: 1.23).count == DotShapes.count)
    }
}
