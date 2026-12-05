import Foundation
import simd

// MARK: - Ściany i kolory

struct FaceDef {
    let name: Character
    let n: SIMD3<Float>
    let col: Character
}

/// Kolejność: U, D, F, B, R, L (żółty u góry, zielony z przodu).
let FACES: [FaceDef] = [
    FaceDef(name: "U", n: SIMD3(0, 1, 0), col: "Y"),
    FaceDef(name: "D", n: SIMD3(0, -1, 0), col: "W"),
    FaceDef(name: "F", n: SIMD3(0, 0, 1), col: "G"),
    FaceDef(name: "B", n: SIMD3(0, 0, -1), col: "B"),
    FaceDef(name: "R", n: SIMD3(1, 0, 0), col: "O"),
    FaceDef(name: "L", n: SIMD3(-1, 0, 0), col: "R"),
]

// MARK: - Ruchy

struct MoveSpec {
    let axis: Int
    let layers: [Float]?   // nil = cała kostka
    let s: Int             // znak obrotu dla ruchu zgodnego z zegarem
    let t: Int             // 1, -1 (prim) albo 2
}

private let FACE_AX: [Character: (Int, Float, Int)] = [
    "R": (0, 1, -1), "L": (0, -1, 1), "U": (1, 1, -1), "D": (1, -1, 1), "F": (2, 1, -1), "B": (2, -1, 1),
]

/// Notacja: R, R', R2, Rw, 3Rw, r (= Rw), 2R (sama druga warstwa), M/E/S (warstwy środkowe), x/y/z.
func moveSpec(_ n: Int, _ tok: String) -> MoveSpec? {
    var ch = Array(tok)
    var num = 0
    var hasNum = false
    while let c = ch.first, let d = c.wholeNumberValue, c.isASCII {
        num = num * 10 + d
        hasNum = true
        ch.removeFirst()
    }
    guard let f = ch.first else { return nil }
    ch.removeFirst()
    var wide = false
    if ch.first == "w" {
        wide = true
        ch.removeFirst()
    }
    let t: Int
    switch String(ch) {
    case "": t = 1
    case "'": t = -1
    case "2", "2'": t = 2
    default: return nil
    }
    let h = Float(n - 1) / 2
    if let i = Array("xyz").firstIndex(of: f) {
        if hasNum || wide { return nil }
        return MoveSpec(axis: i, layers: nil, s: -1, t: t)
    }
    if let i = Array("MES").firstIndex(of: f) {
        if hasNum || wide || n < 3 { return nil }
        var inner: [Float] = []
        var v = -h + 1
        while v <= h - 1 + 0.01 {
            inner.append(v)
            v += 1
        }
        return MoveSpec(axis: i, layers: inner, s: i == 2 ? -1 : 1, t: t)
    }
    let upper = Character(String(f).uppercased())
    guard let (axis, side, s) = FACE_AX[upper] else { return nil }
    let lower = upper != f
    var layers: [Float] = []
    if wide || lower {
        let k = hasNum ? num : 2
        if k < 1 || k > n { return nil }
        for j in 0..<k { layers.append(side * (h - Float(j))) }
    } else if hasNum {
        if num < 1 || num > n { return nil }
        layers.append(side * (h - Float(num - 1)))
    } else {
        layers.append(side * h)
    }
    return MoveSpec(axis: axis, layers: layers, s: s, t: t)
}

func parseSeq(_ s: String) -> [String] {
    s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).map(String.init)
}

func invMove(_ m: String) -> String {
    if m.hasSuffix("2'") { return String(m.dropLast()) }
    if m.hasSuffix("2") { return m }
    if m.hasSuffix("'") { return String(m.dropLast()) }
    return m + "'"
}

func isRotation(_ m: String) -> Bool {
    guard let f = m.first else { return false }
    return "xyz".contains(f)
}

/// Obrót o 90° wokół osi (0 = x, 1 = y, 2 = z) w kierunku `s` (+1 / -1).
func rot90(_ v: SIMD3<Float>, axis: Int, s: Int) -> SIMD3<Float> {
    switch axis {
    case 0: return s > 0 ? SIMD3(v.x, -v.z, v.y) : SIMD3(v.x, v.z, -v.y)
    case 1: return s > 0 ? SIMD3(v.z, v.y, -v.x) : SIMD3(-v.z, v.y, v.x)
    default: return s > 0 ? SIMD3(-v.y, v.x, v.z) : SIMD3(v.y, -v.x, v.z)
    }
}

// MARK: - Model kostki N×N (do wyświetlania)

struct NSticker {
    let n0: SIMD3<Float>   // normalna w stanie ułożonym
    let col: Character
}

struct NPiece {
    let id: Int
    var p: SIMD3<Float>
    let st: [NSticker]
    /// Kolumny macierzy obrotu (obrazy osi x, y, z).
    var m: [SIMD3<Float>]

    func normal(_ s: NSticker) -> SIMD3<Float> {
        m[0] * s.n0.x + m[1] * s.n0.y + m[2] * s.n0.z
    }
}

struct NCube {
    let n: Int
    var c: [NPiece] = []

    init(_ n: Int = 3) {
        self.n = n
        let h = Float(n - 1) / 2
        for i in 0..<n {
            for j in 0..<n {
                for k in 0..<n {
                    let p = SIMD3<Float>(Float(i) - h, Float(j) - h, Float(k) - h)
                    if abs(p.x) != h && abs(p.y) != h && abs(p.z) != h { continue }
                    var st: [NSticker] = []
                    for f in FACES where simd_dot(f.n, p) == h {
                        st.append(NSticker(n0: f.n, col: f.col))
                    }
                    c.append(NPiece(id: c.count, p: p, st: st,
                                    m: [SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)]))
                }
            }
        }
    }

    func affected(_ sp: MoveSpec, _ q: NPiece) -> Bool {
        guard let layers = sp.layers else { return true }
        let v = q.p[sp.axis]
        return layers.contains { abs($0 - v) < 0.01 }
    }

    mutating func move(_ tok: String) {
        guard let sp = moveSpec(n, tok) else { return }
        let times = sp.t == 2 ? 2 : 1
        let s = sp.t == -1 ? -sp.s : sp.s
        for i in c.indices where affected(sp, c[i]) {
            for _ in 0..<times {
                c[i].p = rot90(c[i].p, axis: sp.axis, s: s)
                c[i].m = c[i].m.map { rot90($0, axis: sp.axis, s: s) }
            }
        }
    }

    mutating func seq(_ moves: [String]) {
        for m in moves { move(m) }
    }

    /// Ułożona niezależnie od orientacji całej kostki.
    var solved: Bool {
        let h = Float(n - 1) / 2
        for f in FACES {
            var col: Character?
            for q in c where abs(simd_dot(q.p, f.n) - h) < 0.01 {
                for s in q.st where simd_distance(q.normal(s), f.n) < 0.01 {
                    if col == nil { col = s.col } else if col != s.col { return false }
                }
            }
        }
        return true
    }
}
