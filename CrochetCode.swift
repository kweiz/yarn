import Foundation
import simd

struct PatternIssue: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct CrochetProgram {
    enum Stitch: String, CaseIterable {
        case sc, hdc, dc, tr, sl, ch
        var height: Float {
            switch self {
            case .sl: 0.45
            case .ch: 0.75
            case .sc: 1
            case .hdc: 1.4
            case .dc: 1.85
            case .tr: 2.45
            }
        }
    }
    struct Node {
        let stitch: Stitch
        let roots: [Int]
        let color: UInt32
    }
    struct Round {
        let part: Int
        let number: Int
        let nodes: Range<Int>
    }
    var nodes: [Node] = []
    var rounds: [Round] = []
    var seams: [(Int, Int)] = []
    var parts: [Int: String] = [:]
    // A mount poses whole pieces after their yarn has settled. It adds no stitches.
    var mounts: [(moving: Round, base: Round)] = []

    private enum Command {
        case work(Stitch, consumed: Int, produced: Int), color(UInt32), back, returnChain(Int)
    }

    private struct Reader {
        let text: [Character]
        var i = 0
        mutating func take(_ char: Character) -> Bool {
            guard i < text.count, text[i] == char else { return false }
            i += 1
            return true
        }
        mutating func number() throws -> Int? {
            let start = i
            while i < text.count, text[i].isNumber { i += 1 }
            guard i > start else { return nil }
            guard let n = Int(String(text[start..<i])), (1...512).contains(n) else {
                throw PatternIssue("Use a count from 1 to 512.")
            }
            return n
        }
        mutating func sequence(depth: Int = 0) throws -> [Command] {
            guard depth <= 8 else { throw PatternIssue("Too many nested groups.") }
            var result: [Command] = []
            while i < text.count && text[i] != ")" {
                let repeats = try number() ?? 1
                let item: [Command]
                if take("(") {
                    item = try sequence(depth: depth + 1)
                    guard take(")") else { throw PatternIssue("Missing closing parenthesis.") }
                } else {
                    let start = i
                    while i < text.count && text[i].isLetter { i += 1 }
                    let word = String(text[start..<i])
                    if word == "color" || word == "col" {
                        guard take("["), take("#") else { throw PatternIssue("Use color[#RRGGBB].") }
                        let start = i
                        while i < text.count && text[i].isHexDigit { i += 1 }
                        guard i-start == 6, let rgb = UInt32(String(text[start..<i]), radix: 16), take("]") else {
                            throw PatternIssue("Expected a six-digit hex color.")
                        }
                        item = [.color(rgb)]
                    } else if word == "bk" { item = [.back] }
                    else if word == "r" {
                        guard take("["), let n = try number(), take("]") else { throw PatternIssue("Expected r[n].") }
                        item = [.returnChain(n)]
                    } else if word == "inc" || word == "dec" {
                        item = [.work(.sc, consumed: word == "inc" ? 1 : 2, produced: word == "inc" ? 2 : 1)]
                    } else {
                        guard let stitch = Stitch(rawValue: word) else { throw PatternIssue("Unknown command near ‘\(String(text[start...].prefix(14)))’.") }
                        var consume = stitch == .ch ? 0 : 1
                        var produce = 1
                        if let n = try number() {
                            let start = i
                            while i < text.count && text[i].isLetter { i += 1 }
                            switch String(text[start..<i]) {
                            case "inc": produce = n
                            case "tog": consume = n
                            default: throw PatternIssue("Expected inc or tog after stitch count.")
                            }
                        }
                        item = [.work(stitch, consumed: consume, produced: produce)]
                    }
                }
                guard result.count + item.count * repeats <= 2048 else { throw PatternIssue("Round is too large.") }
                for _ in 0..<repeats { result += item }
                if i == text.count || text[i] == ")" { break }
                guard take(",") else { throw PatternIssue("Separate commands with commas.") }
            }
            guard !result.isEmpty else { throw PatternIssue("Empty round or group.") }
            return result
        }
    }

    static func compile(_ source: String) throws -> Self {
        guard source.utf8.count <= 100_000 else { throw PatternIssue("Pattern is too large.") }
        var program = Self()
        var part = 1
        var previous: [Int] = []
        var nextRound = 1
        var color: UInt32 = 0xD6BFA8
        var pendingSeams: [(Int, String)] = []
        var pendingMounts: [(Int, String)] = []
        for (offset, raw) in source.components(separatedBy: .newlines).enumerated() {
            let line = raw.components(separatedBy: "//")[0].trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            do {
                let fields = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
                guard fields.count == 2 else { throw PatternIssue("Expected a part or round label followed by a colon.") }
                let label = fields[0].trimmingCharacters(in: .whitespaces).uppercased()
                let body = fields[1].trimmingCharacters(in: .whitespaces)
                if label == "SEW" { pendingSeams.append((offset + 1, body)); continue }
                if label == "MOUNT" { pendingMounts.append((offset + 1, body)); continue }
                guard let n = Int(label.dropFirst()), n >= 0 else { throw PatternIssue("Invalid label ‘\(label)’.") }
                if label.first == "P" {
                    guard n > 0, program.parts[n] == nil else { throw PatternIssue("Duplicate or invalid part.") }
                    part = n
                    program.parts[n] = body
                    previous = []; nextRound = 1; color = 0xD6BFA8
                    continue
                }
                guard label.first == "R" else { throw PatternIssue("Expected P, R or SEW.") }
                if n == 0 && nextRound == 1 && body.lowercased() == "mr" { continue }
                guard n == nextRound else { throw PatternIssue("Expected R\(nextRound).") }
                if program.parts[part] == nil { program.parts[part] = "Pattern" }
                var reader = Reader(text: Array(body.lowercased().filter { !$0.isWhitespace }))
                let commands = try reader.sequence()
                guard reader.i == reader.text.count else { throw PatternIssue("Unexpected closing parenthesis.") }
                let start = program.nodes.count
                var cursor = 0
                var chains: [Int] = []
                var branch: [Int] = []
                for command in commands {
                    switch command {
                    case .color(let rgb): color = rgb
                    case .back:
                        guard cursor > 0 else { throw PatternIssue("bk needs a preceding root.") }
                        cursor -= 1
                    case .returnChain(let depth):
                        guard depth <= chains.count else { throw PatternIssue("r[n] exceeds the current chain.") }
                        branch = Array(chains.prefix(chains.count - depth + 1))
                    case let .work(stitch, consumed, produced):
                        var roots: [Int] = []
                        if consumed > 0 {
                            if !branch.isEmpty {
                                guard consumed <= branch.count else { throw PatternIssue("Decrease exceeds chain roots.") }
                                for _ in 0..<consumed { roots.append(branch.removeLast()) }
                            } else if n > 1 {
                                guard cursor + consumed <= previous.count else { throw PatternIssue("Too many stitches for the previous round.") }
                                roots = Array(previous[cursor..<(cursor + consumed)])
                                cursor += consumed
                            }
                        }
                        if stitch != .ch { chains.removeAll() }
                        for _ in 0..<produced {
                            guard program.nodes.count < 6000 else { throw PatternIssue("Preview supports up to 6,000 stitches.") }
                            if stitch == .ch { chains.append(program.nodes.count) }
                            program.nodes.append(Node(stitch: stitch, roots: roots, color: color))
                        }
                    }
                }
                guard program.nodes.count > start, cursor == previous.count else { throw PatternIssue("Used \(cursor) of \(previous.count) roots.") }
                let range = start..<program.nodes.count
                program.rounds.append(Round(part: part, number: n, nodes: range))
                previous = Array(range)
                nextRound += 1
            } catch { throw PatternIssue("Line \(offset + 1): \(error.localizedDescription)") }
        }
        guard !program.rounds.isEmpty else { throw PatternIssue("Enter at least one round.") }
        guard Set(program.parts.keys) == Set(program.rounds.map(\.part)) else { throw PatternIssue("Each part needs a round.") }
        for (line, body) in pendingMounts {
            let pattern = #/^P(\d+)R(\d+)\s+ON\s+P(\d+)R(\d+)$/#
            guard let m = body.uppercased().wholeMatch(of: pattern),
                  let moving = program.rounds.first(where: { $0.part == Int(m.1) && $0.number == Int(m.2) }),
                  let base = program.rounds.first(where: { $0.part == Int(m.3) && $0.number == Int(m.4) }),
                  moving.part != base.part, moving.nodes.count >= 3, base.nodes.count >= 3,
                  !program.mounts.contains(where: { $0.moving.part == moving.part || $0.base.part == moving.part }) else {
                throw PatternIssue("Line \(line): mount a free piece on a base with MOUNT: P2R8 on P1R1. Place bases first and use rounds of at least three stitches.")
            }
            program.mounts.append((moving, base))
        }
        for (line, body) in pendingSeams {
            let ends = body.uppercased().filter { !$0.isWhitespace }.split(separator: "-")
            guard ends.count == 2 else { throw PatternIssue("Line \(line): SEW expects two stitch ranges.") }
            func indices(_ text: Substring) throws -> [Int] {
                let regex = #/^P(\d+)R(\d+)S(\d+)(?::S(\d+))?$/#
                guard let m = text.wholeMatch(of: regex), let p = Int(m.1), let r = Int(m.2),
                      let round = program.rounds.first(where: { $0.part == p && $0.number == r }),
                      let first = Int(m.3), let last = Int(m.4 ?? m.3),
                      (1...round.nodes.count).contains(first), (1...round.nodes.count).contains(last) else {
                    throw PatternIssue("Line \(line): invalid sewing reference.")
                }
                return stride(from: first, through: last, by: first <= last ? 1 : -1).map { round.nodes.lowerBound + $0 - 1 }
            }
            let a = try indices(ends[0]), b = try indices(ends[1])
            guard a.count == b.count else { throw PatternIssue("Line \(line): sewing ranges must match in length.") }
            program.seams += zip(a,b).map { ($0,$1) }
        }
        return program
    }
}

extension CrochetProgram {
    struct Surface: Sendable {
        let name: String
        let color: UInt32
        let strand: YarnRoundMesh
    }

    private typealias V = SIMD3<Float>
    private struct Bond {
        let a: Int, b: Int
        let length: Float, stiffness: Float
    }

    private func seedRounds(_ rows: [Round], origin: Float, extent: Float,
                            points: inout [V], bonds: inout [Bond]) {
        // A dart sewn within a round cups the fabric across the seam axis.
        // Seed that bending mode before applying the measured stitch constraints.
        let dart = rows.lazy.compactMap { row in
            seams.first { row.nodes.contains($0.0) && row.nodes.contains($0.1) }.map { (row, $0) }
        }.first
        var seamAngle: Float = 0
        if let (row, (a, b)) = dart {
            let step = 2 * Float.pi / Float(row.nodes.count)
            let start = Float(a - row.nodes.lowerBound) * step
            let delta = Float(b - a) * step
            seamAngle = start + 0.5 * atan2(sin(delta), cos(delta))
        }
        var angles: [Int: Float] = [:]
        var lastRadius: Float = 0
        var elevation: Float = 0
        for row in rows {
            let count = row.nodes.count
            let reach = row.nodes.reduce(Float(0)) { $0 + nodes[$1].stitch.height } / Float(count)
            let naturalRadius = Float(count) / (2 * .pi)
            let dr = min(1.32 * reach, max(-reach, naturalRadius - lastRadius))
            let radius = max(naturalRadius * 0.70, lastRadius + dr)
            elevation += sqrt(max(0.012, reach * reach - dr * dr))
            let excess = max(0, naturalRadius - radius)
            // Work each increase above its actual parent. A returning chain
            // doubles back over its own roots rather than spreading around the rim.
            var siblings: [Int: Int] = [:]
            for i in row.nodes {
                if let root = nodes[i].roots.first { siblings[root, default: 0] += 1 }
            }
            var visited: [Int: Int] = [:]
            var chainReach: [Int: Float] = [:]
            func advancesAroundRound(_ node: Node) -> Bool {
                node.stitch != .ch && !(node.roots.first.map(row.nodes.contains) ?? false)
            }
            let bodyCount = row.nodes.count { advancesAroundRound(nodes[$0]) }
            var bodyOffset = 0
            var lastReach: Float = 0
            for (offset, i) in row.nodes.enumerated() {
                var theta = 2 * Float.pi * Float(offset) / Float(count)
                var reachOut: Float = 0
                let node = nodes[i]
                if let root = node.roots.first, let baseAngle = angles[root] {
                    let k = visited[root, default: 0]
                    let total = siblings[root, default: 1]
                    visited[root] = k + 1
                    let spread = (Float(k) + 0.5) / Float(total) - 0.5
                    let lastAngle = angles[node.roots.last!] ?? baseAngle
                    theta = baseAngle + 0.5 * atan2(sin(lastAngle-baseAngle), cos(lastAngle-baseAngle))
                          + spread / max(lastRadius, 0.5)
                    if let distance = chainReach[root] {
                        reachOut = distance
                    } else {
                        let regular = 2 * Float.pi * Float(bodyOffset) / Float(max(bodyCount, 1))
                        theta += 0.60 * atan2(sin(regular - theta), cos(regular - theta))
                    }
                } else if node.stitch == .ch, bodyCount > 0, offset > 0 {
                    theta = angles[i - 1]!
                    reachOut = lastReach + 0.66
                    chainReach[i] = reachOut
                }
                if advancesAroundRound(node) {
                    bodyOffset += 1
                }
                angles[i] = theta
                lastReach = reachOut
                let r = radius + reachOut
                let angle = theta - seamAngle
                let axial = r * cos(angle)
                let across = r * sin(angle)
                var x = axial, z = across
                var y = elevation
                if dart != nil {
                    let bendRadius = max(2.8, extent * 0.53)
                    let bend = max(-1.48, min(1.48, across / bendRadius))
                    z = bendRadius * sin(bend)
                    y += bendRadius * (1 - cos(bend))
                    // Lift the fabric either side of the pinched seam.
                    let fold = max(0, cos(angle))
                    let rim = min(1, r * r / (bendRadius * bendRadius))
                    y += rim * (0.30 * r * fold * fold + 0.42 * max(0, -axial))
                    x -= rim * 0.14 * r * fold * fold
                }
                y += 0.45 * excess * cos(3 * angle)
                points[i] = [origin + x * cos(seamAngle) - z * sin(seamAngle), y,
                             x * sin(seamAngle) + z * cos(seamAngle)]
                if count > 1 {
                    let next = row.nodes.lowerBound + (offset + 1) % count
                    bonds.append(Bond(a: i, b: next, length: 1, stiffness: 0.7))
                }
                for root in nodes[i].roots {
                    bonds.append(Bond(a: i, b: root, length: nodes[i].stitch.height * 0.84, stiffness: 0.72))
                }
            }
            lastRadius = radius
        }
    }

    func simulate() throws -> [Surface] {
        var points = Array(repeating: V.zero, count: nodes.count)
        var bonds: [Bond] = []
        var groups: [Int: [Round]] = [:]
        for round in rounds { groups[round.part, default: []].append(round) }
        var nextX: Float = 0
        for part in groups.keys.sorted() {
            let rows = groups[part]!
            let extent = Float(rows.map { $0.nodes.count }.max()!) / (2 * .pi)
            let origin = nextX + extent
            nextX += 2 * extent + 3
            seedRounds(rows, origin: origin, extent: extent, points: &points, bonds: &bonds)
        }
        // Bring connected pieces together before relaxing their sewing constraints.
        // Otherwise long seams start stretched across the layout for unconnected parts.
        let owner = rounds.flatMap { Array(repeating: $0.part, count: $0.nodes.count) }
        var placed = Set<Int>()
        for seedPart in groups.keys.sorted() where !placed.contains(seedPart) {
            placed.insert(seedPart)
            var frontier = [seedPart]
            while let fixed = frontier.popLast() {
                var offsets: [Int: [V]] = [:]
                for (a,b) in seams {
                    if owner[a] == fixed && !placed.contains(owner[b]) {
                        offsets[owner[b], default: []].append(points[a] - points[b])
                    } else if owner[b] == fixed && !placed.contains(owner[a]) {
                        offsets[owner[a], default: []].append(points[b] - points[a])
                    }
                }
                for part in offsets.keys.sorted() {
                    let shifts = offsets[part]!
                    let translation = shifts.reduce(V.zero,+) / Float(shifts.count)
                    for row in groups[part]! {
                        for i in row.nodes { points[i] += translation }
                    }
                    placed.insert(part)
                    frontier.append(part)
                }
            }
        }
        for (a,b) in seams { bonds.append(Bond(a: a,b: b,length: 0.42,stiffness: 0.88)) }
        let seed = points
        let up = V(0,1,0)
        // Position-based relaxation of stitch spacing, parent links, sewing and nearby contacts.
        func correct(_ a: Int, _ b: Int, _ target: Float, _ stiffness: Float) {
            let delta = points[b] - points[a]
            let length = simd_length(delta)
            let axis = length > 0.00001 ? delta / length : up
            let shift = axis * ((length - target) * stiffness * 0.5)
            points[a] += shift; points[b] -= shift
        }
        for _ in 0..<64 {
            try Task.checkCancellation()
            for i in points.indices { points[i] += (seed[i] - points[i]) * 0.055 }
            for b in bonds { correct(b.a, b.b, b.length, b.stiffness) }
            var cells: [SIMD3<Int32>: [Int]] = [:]
            for i in points.indices {
                let p = points[i]
                let cell = SIMD3<Int32>(Int32(floor(p.x)), Int32(floor(p.y)), Int32(floor(p.z)))
                for x: Int32 in -1...1 { for y: Int32 in -1...1 { for z: Int32 in -1...1 {
                    guard let near = cells[cell &+ SIMD3(x,y,z)] else { continue }
                    for j in near where simd_distance_squared(points[i], points[j]) < 0.36 {
                        correct(j,i,0.60,0.52)
                    }
                } } }
                cells[cell, default: []].append(i)
            }
        }

        // Face the specified rounds toward one another and align their centres.
        // Knotly saves this assembly step as part transforms outside its stitch text.
        func frame(of row: Round) -> (centre: V, normal: V) {
            let ring = row.nodes.map { points[$0] }
            let centre = ring.reduce(V.zero, +) / Float(ring.count)
            var area = V.zero
            for i in ring.indices {
                area += simd_cross(ring[(i + 1) % ring.count] - centre, ring[i] - centre)
            }
            return (centre, simd_length_squared(area) > 1e-8 ? simd_normalize(area) : up)
        }
        for (moving, base) in mounts {
            let from = frame(of: moving), to = frame(of: base)
            // First flip about a radial axis, then align the two round normals.
            // This keeps the twist stable even when the normals are parallel.
            let radial = points[moving.nodes.lowerBound] - from.centre
            var axis = radial - from.normal * simd_dot(radial, from.normal)
            if simd_length_squared(axis) < 1e-8 {
                axis = simd_cross(from.normal, abs(from.normal.x) < 0.9 ? V(1,0,0) : up)
            }
            let turn = simd_quatf(from: from.normal, to: to.normal)
                     * simd_quatf(angle: .pi, axis: simd_normalize(axis))
            for row in groups[moving.part]! {
                for i in row.nodes {
                    points[i] = to.centre + turn.act(points[i] - from.centre)
                }
            }
        }

        var surfaces: [Surface] = []
        for part in groups.keys.sorted() {
            var yarn = CoasterYarnRelaxation.Strand()
            var crowns: [Int: Int] = [:]
            var spans: [(start: Int, color: UInt32)] = []
            for row in groups[part]! {
                try Task.checkCancellation()
                let ids = row.nodes
                let foundation = frame(of: row)
                let centre = foundation.centre
                var ringSamples: [Int] = []
                if row.number == 1, ids.count >= 3, nodes[ids.lowerBound].stitch != .ch {
                    let radial = points[ids.lowerBound] - centre
                    let projected = radial - foundation.normal * simd_dot(radial, foundation.normal)
                    if simd_length_squared(projected) > 1e-8 {
                        let x = simd_normalize(projected)
                        let z = simd_cross(x, foundation.normal)
                        let cap = centre - foundation.normal * 0.56
                        let segments = max(12, ids.count)
                        let ring = (0...segments).map { k -> V in
                            let t = Float(k) / Float(segments) * 2 * .pi
                            return cap + 0.28 * (x * cos(t) + z * sin(t))
                        }
                        ringSamples = yarn.append(ring)
                    }
                }
                for (offset, i) in ids.enumerated() {
                    let node = nodes[i], p = points[i]
                    if spans.last?.color != node.color {
                        let start = spans.isEmpty ? 0 : yarn.points.count - 1
                        spans.append((start, node.color))
                    }
                    let next = points[ids.lowerBound + (offset + 1) % ids.count]
                    let prev = points[ids.lowerBound + (offset + ids.count - 1) % ids.count]
                    func unit(_ v: V, fallback: V) -> V {
                        simd_length_squared(v) > 1e-8 ? simd_normalize(v) : fallback
                    }
                    let tangent = unit(next - prev, fallback: V(0,0,1))
                    let roots = node.roots.map { points[$0] }
                    let ringSample = ringSamples.isEmpty ? nil : ringSamples[offset * (ringSamples.count - 1) / ids.count]
                    let foot = roots.first ?? ringSample.map { yarn.points[$0] } ?? (node.stitch == .ch && offset > 0 ? prev : centre - 0.48 * foundation.normal)
                    let post = p - foot
                    let along = unit(post - tangent * simd_dot(tangent, post), fallback: up)
                    let face = unit(simd_cross(tangent, along), fallback: up)
                    // The two legs enter opposite sides of the parent crown. Taller
                    // stitches wind around the returning leg for each yarn-over.
                    let width = max(0.34, min(0.60, 0.25 * (simd_distance(next,p) + simd_distance(prev,p))))
                    var path = [p - tangent * width + face * 0.18]
                    var contacts: [(Int,Int)] = []
                    let anchors = roots.isEmpty ? [foot + (node.stitch == .ch ? V.zero : 0.13 * along)] : roots
                    for (k, base) in anchors.enumerated() {
                        path += [base + tangent * -0.26 + face * 0.23,
                                 base - along * 0.12 - face * 0.13,
                                 base + tangent * 0.23 - face * 0.24]
                        if k < node.roots.count, let sample = crowns[node.roots[k]] {
                            contacts.append((path.count - 2, sample))
                        } else if let ringSample, node.stitch != .ch {
                            contacts.append((path.count - 2, ringSample))
                        }
                    }
                    let turns: Int
                    switch node.stitch {
                    case .hdc, .dc: turns = 1
                    case .tr: turns = 2
                    default: turns = 0
                    }
                    if turns > 0, let base = anchors.last {
                        for step in 1...(turns * 6) {
                            let t = Float(step) / Float(turns * 6)
                            let phase = 2 * Float.pi * Float(turns) * t
                            let spine = base + (p - base) * (0.20 + 0.63 * t)
                            path.append(spine + tangent * (0.23 * cos(phase))
                                            + face * (0.24 * sin(phase) - 0.08))
                        }
                    }
                    // A folded crown crosses the top of each post to make the
                    // braided edge, including the exposed crowns of the last round.
                    path += [p - tangent * (width * 0.68) - face * 0.20,
                             p + along * 0.24 + face * 0.06,
                             p + tangent * (width * 0.80) + face * 0.24,
                             p + tangent * width - along * 0.08]
                    let indices = yarn.append(path)
                    crowns[i] = indices[indices.count - 3]
                    for (k,sample) in contacts {
                        yarn.attachments.append(.init(a: indices[k], b: sample))
                    }
                }
                // Carry the working strand through the first crown to close the joined round.
                if let first = crowns[ids.lowerBound] {
                    let p = yarn.points[first]
                    let join = yarn.append([p + foundation.normal * 0.33,
                                            p + foundation.normal * 0.22 + (points[ids.lowerBound] - centre) * 0.04])
                    yarn.attachments.append(.init(a: join[0],b: first))
                }
            }
            guard let relaxed = CoasterYarnRelaxation.relax(yarn, floorHeight: nil, contactRadius: 0.245) else { throw CancellationError() }
            let scale: Float = 0.0045
            // Fair the contact solver's sample-scale kinks before sweeping the tube.
            var smooth = relaxed
            for _ in 0..<3 {
                let previous = smooth
                for i in 1..<(previous.count - 1) {
                    smooth[i] = 0.5 * previous[i] + 0.25 * (previous[i-1] + previous[i+1])
                }
            }
            let rings = CoasterYarnRelaxation.makeRings(smooth, scale: scale)
            for (i, span) in spans.enumerated() {
                let end = i + 1 < spans.count ? spans[i+1].start : rings.count-1
                surfaces.append(Surface(name: "P\(part)-\(i+1)", color: span.color,
                    strand: YarnRoundMesh(rings: Array(rings[span.start...end]), radius: 0.305 * scale,
                                          startsStrand: i == 0, endsStrand: i+1 == spans.count)))
            }
        }
        return surfaces
    }
}
