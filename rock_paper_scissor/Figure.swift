//
//  Figure.swift
//  rock_paper_scissor
//
//  Rock, paper and scissors as 3D halftone: clouds of dots whose size
//  follows the light, the way a printed poster shades a form.
//

import SwiftUI
import simd

typealias Point3 = SIMD3<Double>

/// One halftone dot on a figure's surface.
struct Dot {
    var position: Point3
    var normal: Point3
    /// 1 for closed solids (dots on the far side are hidden), 0 for thin sheets.
    var solid = 0.0
    /// Nudges the tone so overlapping flat parts stay distinguishable.
    var bias = 0.0
    /// Scales the dot down where a figure packs its dots closely.
    var size = 1.0
}

// MARK: - Dot clouds

enum DotShapes {
    static let count = 640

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

    static func dots(_ move: Move, t: Double) -> [Dot] {
        switch move {
        case .rock: rock(t)
        case .paper: paper(t)
        case .scissors: scissors(t)
        }
    }

    /// Loose dots drifting in a cloud, before they gather into a figure.
    static func scattered(t: Double) -> [Dot] {
        (0..<count).map { i in
            let d = scatter[i]
            let n = Double(i)
            // cheap per-dot random numbers that stay the same every frame
            let h1 = (sin(n * 12.9898) * 43758.5453).magnitude.truncatingRemainder(dividingBy: 1)
            let h2 = (sin(n * 78.233) * 12543.123).magnitude.truncatingRemainder(dividingBy: 1)
            let r = 0.2 + 0.62 * h1.squareRoot()
            let drift = Point3(
                sin(t * 0.9 + n * 1.7),
                cos(t * 0.7 + n * 2.3),
                sin(t * 0.8 + n * 0.9)
            ) * 0.05
            return Dot(
                position: Point3(d.x * r, d.y * r * 1.35, d.z * r) + drift,
                normal: d,
                size: 0.3 + 0.5 * h2
            )
        }
    }

    static func mix(_ a: [Dot], _ b: [Dot], _ f: Double) -> [Dot] {
        if f <= 0 { return a }
        if f >= 1 { return b }
        return zip(a, b).map { p, q in
            Dot(
                position: p.position + (q.position - p.position) * f,
                normal: p.normal + (q.normal - p.normal) * f,
                solid: p.solid + (q.solid - p.solid) * f,
                bias: p.bias + (q.bias - p.bias) * f,
                size: p.size + (q.size - p.size) * f
            )
        }
    }

    static func smooth(_ x: Double) -> Double {
        let c = clamp(x)
        return c * c * (3 - 2 * c)
    }

    static func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }

    // A lumpy boulder that slowly breathes.
    private static func rock(_ t: Double) -> [Dot] {
        sphere.enumerated().map { i, d in
            let r = 0.76
                + 0.10 * sin(3.1 * d.x + 1.3) * cos(2.3 * d.y)
                + 0.07 * sin(4.7 * d.z + 0.5 * d.x)
                + 0.012 * sin(t * 2 + Double(i))
            return Dot(
                position: Point3(d.x * r, d.y * r * 0.82, d.z * r),
                normal: Point3(d.x, d.y / 0.82, d.z),
                solid: 1
            )
        }
    }

    // A sheet rippling in the wind; the ripples show up as bands of tone.
    private static func paper(_ t: Double) -> [Dot] {
        let cols = 20, rows = count / 20
        let raw = (0..<count).map { i -> Dot in
            let x = (Double(i % cols) / Double(cols - 1) - 0.5) * 1.2
            let y = (Double(i / cols) / Double(rows - 1) - 0.5) * 1.6
            let (a, b) = (y * 3 + t * 2.2, x * 5 + t * 1.4)
            let z = 0.11 * sin(a) + 0.05 * sin(b)
            // surface normal from the slope of the ripples
            let normal = Point3(-0.05 * 5 * cos(b), -0.11 * 3 * cos(a), 1)
            return Dot(position: Point3(x, y, z), normal: normal, size: 0.85)
        }
        return order.map { raw[$0] }
    }

    // Two blades with ring handles, snipping.
    private static func scissors(_ t: Double) -> [Dot] {
        let open = 0.30 + 0.20 * sin(t * 3.2)
        var raw: [Dot] = []
        raw.reserveCapacity(count)
        for side in [-1.0, 1.0] {
            let d = SIMD2(sin(side * open), cos(side * open))
            let n = SIMD2(d.y, -d.x)
            let z = side * 0.05
            func add(_ p: SIMD2<Double>) {
                raw.append(Dot(
                    position: Point3(p.x * 0.95, p.y * 0.95 - 0.06, z),
                    normal: Point3(0, 0, 1),
                    bias: side < 0 ? -0.25 : 0,
                    size: 0.5
                ))
            }
            let perArm = raw.count + count / 2
            for k in 0..<27 { // tapered blade, filled with rows of dots
                let u = Double(k) / 26 * 0.95
                let w = 0.11 * (1 - u / 0.95) + 0.006
                let across = max(1, Int((2 * w / 0.034).rounded()) + 1)
                for j in 0..<across {
                    let off = across == 1 ? 0 : (Double(j) / Double(across - 1) - 0.5) * 2 * w
                    add(d * u + n * off)
                }
            }
            for k in 1...8 { // shank down to the handle
                let p = -d * (Double(k) / 8 * 0.28)
                add(p + n * 0.03)
                add(p - n * 0.03)
            }
            // handle: whatever dots are left, spread over four concentric rings
            let centre = -d * 0.56
            let radii = [0.16, 0.20, 0.24, 0.28]
            let left = perArm - raw.count
            var placed = 0
            for (r, radius) in radii.enumerated() {
                let n = r == radii.count - 1 ? left - placed : Int(Double(left) * radius / 0.88)
                for k in 0..<n {
                    let a = Double(k) / Double(n) * 2 * .pi
                    add(centre + SIMD2(cos(a), sin(a)) * radius)
                }
                placed += n
            }
        }
        return order.map { raw[$0] }
    }
}

// MARK: - Renderer

enum FigureMode: Equatable {
    case shape(Move)
    /// Loose dots, not yet a figure.
    case scattered
}

/// Draws a figure as flat halftone dots in perspective. The dots gather into a
/// new shape whenever `mode` changes and burst apart while `shattered` is true.
struct FigureView: View {
    var mode: FigureMode
    var tint: Color
    var shattered = false
    /// Draw every n-th dot (used for the small picker figures).
    var stride = 1
    /// Diameter of a fully lit dot.
    var dotSize: CGFloat = 5.6
    /// Offsets the idle sway so two figures don't move in lockstep.
    var sway = 0.0

    @State private var snapshot: [Dot] = []
    @State private var morphStart = Date.distantPast
    @State private var shatterChange = Date.distantPast

    private static let morphTime = 0.6
    private static let light = simd_normalize(Point3(-0.5, 0.6, 0.6))

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, at: timeline.date)
            }
        }
        .onChange(of: mode) { old, _ in
            let now = Date()
            snapshot = dots(for: old, at: now)
            morphStart = now
        }
        .onChange(of: shattered) {
            shatterChange = Date()
        }
    }

    private func target(_ mode: FigureMode, _ t: Double) -> [Dot] {
        switch mode {
        case .shape(let move): DotShapes.dots(move, t: t)
        case .scattered: DotShapes.scattered(t: t)
        }
    }

    /// Where the dots are right now, including any morph in progress.
    private func dots(for mode: FigureMode, at date: Date) -> [Dot] {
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
        let cloud = dots(for: mode, at: date)
        let burst = DotShapes.clamp(shatterAmount(at: date))
        guard burst < 1 else { return }

        let yaw = sin(t * 0.7 + sway) * 0.7
        let pitch = 0.22 * sin(t * 0.5 + sway)
        let (sy, cy) = (sin(yaw), cos(yaw))
        let (sp, cp) = (sin(pitch), cos(pitch))
        func rotate(_ p: Point3) -> Point3 {
            // around Y, then tilt around X
            let x = p.x * cy + p.z * sy
            let z0 = -p.x * sy + p.z * cy
            return Point3(x, p.y * cp - z0 * sp, p.y * sp + z0 * cp)
        }

        // figures are taller than wide, so let narrow cells use their height
        let scale = Double(min(size.width * 0.58, size.height * 0.46))
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        var path = Path()

        for i in Swift.stride(from: 0, to: cloud.count, by: stride) {
            let dot = cloud[i]
            var p = dot.position
            if burst > 0 {
                p += simd_normalize(p + DotShapes.scatter[i] * 0.6) * burst * 1.5
            }
            p = rotate(p)
            var normal = simd_normalize(rotate(dot.normal))

            // hide the far side of solids; light thin sheets from either side
            let facing = normal.z
            if facing < 0 { normal = -normal }
            let hidden = dot.solid * DotShapes.clamp(-facing * 6)

            let lit = max(0, simd_dot(normal, Self.light))
            let tone = DotShapes.clamp(0.16 + 0.84 * lit + dot.bias)

            let f = 3 / (3 - p.z) // perspective
            let d = dotSize * dot.size * f * tone * (1 - hidden) * (1 - burst)
            guard d > 0.3 else { continue }
            path.addEllipse(in: CGRect(
                x: centre.x + p.x * f * scale - d / 2,
                y: centre.y - p.y * f * scale - d / 2,
                width: d, height: d
            ))
        }
        context.fill(path, with: .color(tint))
    }
}
