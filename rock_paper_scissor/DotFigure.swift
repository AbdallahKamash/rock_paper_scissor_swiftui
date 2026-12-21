//
//  DotFigure.swift
//  rock_paper_scissor
//
//  Rock, paper and scissors as animated 3D point clouds.
//

import SwiftUI
import simd

typealias Point3 = SIMD3<Double>

// MARK: - Point clouds

enum DotShapes {
    static let count = 420

    /// Evenly spread unit vectors (Fibonacci sphere).
    private static let sphere: [Point3] = (0..<count).map { i in
        let y = 1 - 2 * (Double(i) + 0.5) / Double(count)
        let r = (1 - y * y).squareRoot()
        let a = Double(i) * 2.399963229728653
        return Point3(cos(a) * r, y, sin(a) * r)
    }

    /// Fixed shuffle so morphs between figures look like a swarm, not a wipe.
    private static let order: [Int] = {
        var idx = Array(0..<count)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        for i in stride(from: count - 1, to: 0, by: -1) {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            idx.swapAt(i, Int((seed >> 33) % UInt64(i + 1)))
        }
        return idx
    }()

    /// Direction each dot flies in when a figure is shattered.
    static let scatter: [Point3] = (0..<count).map { sphere[order[$0]] }

    static func points(_ move: Move, t: Double) -> [Point3] {
        switch move {
        case .rock: rock(t)
        case .paper: paper(t)
        case .scissors: scissors(t)
        }
    }

    /// Rapidly cycles through all three figures (the computer "thinking").
    static func shuffle(t: Double) -> [Point3] {
        let step = t / 0.45
        let k = Int(step.rounded(.down))
        let f = step - Double(k)
        let from = Move(rawValue: ((k % 3) + 3) % 3)!
        return mix(points(from, t: t), points(from.next, t: t), smooth(f))
    }

    static func mix(_ a: [Point3], _ b: [Point3], _ f: Double) -> [Point3] {
        if f <= 0 { return a }
        if f >= 1 { return b }
        return zip(a, b).map { $0 + ($1 - $0) * f }
    }

    static func smooth(_ x: Double) -> Double {
        let c = min(max(x, 0), 1)
        return c * c * (3 - 2 * c)
    }

    // A lumpy boulder that slowly breathes.
    private static func rock(_ t: Double) -> [Point3] {
        sphere.enumerated().map { i, d in
            let r = 0.74
                + 0.10 * sin(3.1 * d.x + 1.3) * cos(2.3 * d.y)
                + 0.07 * sin(4.7 * d.z + 0.5 * d.x)
                + 0.015 * sin(t * 2 + Double(i))
            return Point3(d.x * r, d.y * r * 0.82, d.z * r)
        }
    }

    // A sheet rippling in the wind.
    private static func paper(_ t: Double) -> [Point3] {
        let cols = 20, rows = count / 20
        let raw = (0..<count).map { i -> Point3 in
            let x = (Double(i % cols) / Double(cols - 1) - 0.5) * 1.2
            let y = (Double(i / cols) / Double(rows - 1) - 0.5) * 1.6
            let z = 0.11 * sin(y * 3 + t * 2.2) + 0.05 * sin(x * 5 + t * 1.4)
            return Point3(x, y, z)
        }
        return order.map { raw[$0] }
    }

    // Two blades with ring handles, snipping.
    private static func scissors(_ t: Double) -> [Point3] {
        let open = 0.30 + 0.20 * sin(t * 3.2)
        var raw: [Point3] = []
        raw.reserveCapacity(count)
        for side in [-1.0, 1.0] {
            let d = SIMD2(sin(side * open), cos(side * open))
            let n = SIMD2(d.y, -d.x)
            let z = side * 0.05
            func add(_ p: SIMD2<Double>, dz: Double = 0) {
                raw.append(Point3(p.x * 0.95, p.y * 0.95 - 0.1, z + dz))
            }
            for k in 0..<30 { // tapered blade, three rows of dots
                let u = Double(k) / 29 * 0.95
                let w = 0.07 * (1 - u / 0.95) + 0.01
                add(d * u + n * w)
                add(d * u)
                add(d * u - n * w)
            }
            for k in 1...10 { // shank down to the handle
                let p = -d * (Double(k) / 10 * 0.3)
                add(p + n * 0.02)
                add(p - n * 0.02)
            }
            let centre = -d * 0.55
            for k in 0..<50 { // handle ring, two dots thick
                let a = Double(k) / 50 * 2 * .pi
                let rim = centre + SIMD2(cos(a), sin(a)) * 0.25
                add(rim, dz: 0.04)
                add(rim, dz: -0.04)
            }
        }
        return order.map { raw[$0] }
    }
}

// MARK: - Renderer

enum FigureMode: Equatable {
    case shape(Move)
    case shuffle
}

/// Draws a figure as glowing dots in perspective, morphing whenever `mode`
/// changes and bursting apart while `shattered` is true.
struct DotFigureView: View {
    var mode: FigureMode
    var tint: Color
    var shattered = false
    /// Draw every n-th dot (used for the small picker figures).
    var stride = 1
    var dotSize: CGFloat = 2.6
    /// Offsets the idle sway so two figures don't move in lockstep.
    var sway = 0.0

    @State private var snapshot: [Point3] = []
    @State private var morphStart = Date.distantPast
    @State private var shatterChange = Date.distantPast

    private static let morphTime = 0.45

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, at: timeline.date)
            }
        }
        .shadow(color: tint.opacity(0.65), radius: 7)
        .onChange(of: mode) { old, _ in
            let now = Date()
            snapshot = points(for: old, at: now)
            morphStart = now
        }
        .onChange(of: shattered) {
            shatterChange = Date()
        }
    }

    private func target(_ mode: FigureMode, _ t: Double) -> [Point3] {
        switch mode {
        case .shape(let move): DotShapes.points(move, t: t)
        case .shuffle: DotShapes.shuffle(t: t)
        }
    }

    /// Where the dots are right now, including any morph in progress.
    private func points(for mode: FigureMode, at date: Date) -> [Point3] {
        let goal = target(mode, date.timeIntervalSinceReferenceDate)
        let progress = date.timeIntervalSince(morphStart) / Self.morphTime
        guard progress < 1, snapshot.count == goal.count else { return goal }
        return DotShapes.mix(snapshot, goal, DotShapes.smooth(progress))
    }

    private func shatterAmount(at date: Date) -> Double {
        let elapsed = date.timeIntervalSince(shatterChange)
        return shattered
            ? DotShapes.smooth(elapsed / 1.1)
            : 1 - DotShapes.smooth(elapsed / 0.4)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, at date: Date) {
        let t = date.timeIntervalSinceReferenceDate
        let pts = points(for: mode, at: date)
        let burst = max(0, shatterAmount(at: date))

        let yaw = sin(t * 0.7 + sway) * 0.75
        let pitch = 0.22 * sin(t * 0.5 + sway)
        let (sy, cy) = (sin(yaw), cos(yaw))
        let (sp, cp) = (sin(pitch), cos(pitch))

        let scale = Double(min(size.width, size.height)) * 0.46
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)

        for i in Swift.stride(from: 0, to: pts.count, by: stride) {
            var p = pts[i]
            if burst > 0 {
                p += (simd_normalize(p + DotShapes.scatter[i] * 0.6)) * burst * 1.5
            }
            // rotate around Y, then tilt around X
            let x = p.x * cy + p.z * sy
            let z0 = -p.x * sy + p.z * cy
            let y = p.y * cp - z0 * sp
            let z = p.y * sp + z0 * cp

            let f = 3 / (3 - z) // perspective
            let depth = min(max((z + 1) / 2, 0), 1)
            let r = dotSize * f * (0.65 + 0.5 * depth)
            let rect = CGRect(
                x: centre.x + x * f * scale - r / 2,
                y: centre.y - y * f * scale - r / 2,
                width: r, height: r
            )
            let alpha = (0.3 + 0.7 * depth) * (1 - burst)
            context.fill(Path(ellipseIn: rect), with: .color(tint.opacity(alpha)))
        }
    }
}

// MARK: - Dot-matrix text

/// 5×7 dot-matrix lettering for the countdown and round results.
struct DotText: View {
    var text: String
    var color: Color
    var pitch: CGFloat = 8

    var body: some View {
        let chars = Array(text)
        Canvas { context, _ in
            for (ci, ch) in chars.enumerated() {
                guard let rows = Self.glyphs[ch] else { continue }
                for (r, row) in rows.enumerated() {
                    for (c, px) in row.enumerated() {
                        let rect = CGRect(
                            x: CGFloat(ci * 6 + c) * pitch,
                            y: CGFloat(r) * pitch,
                            width: pitch * 0.7, height: pitch * 0.7
                        )
                        context.fill(
                            Path(ellipseIn: rect),
                            with: .color(color.opacity(px == "#" ? 1 : 0.09))
                        )
                    }
                }
            }
        }
        .frame(width: CGFloat(chars.count * 6 - 1) * pitch, height: 7 * pitch)
        .shadow(color: color.opacity(0.7), radius: 6)
        .accessibilityElement()
        .accessibilityLabel(text)
    }

    private static let glyphs: [Character: [String]] = [
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
        "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
        "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
        "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
        "N": ["#...#", "##..#", "#.#.#", "#.#.#", "#..##", "#...#", "#...#"],
        "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
        "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
        "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
    ]
}
