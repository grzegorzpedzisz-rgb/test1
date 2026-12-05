import Foundation

let src = try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
let eng = Engine(source: src)
var fails = 0
for n in [2, 3, 4, 5] {
    for method in ["lbl", "cfop"] {
        var total = 0
        for _ in 0..<6 {
            let scr = eng.scramble(n)
            guard let r = eng.solveSync(n: n, method: method, scramble: scr), r.ok, !r.stages.isEmpty else {
                print("FAIL solve", n, method, scr.joined(separator: " "), eng.lastError ?? ""); fails += 1; continue
            }
            var c = NCube(n)
            for m in scr { guard moveSpec(n, m) != nil else { print("BAD TOKEN", m); fails += 1; break }; c.move(m) }
            if c.solved { print("scramble did nothing?") }
            for s in r.segs { for m in s.moves { if moveSpec(n, m) == nil { print("BAD TOKEN", m); fails += 1 }; c.move(m) } }
            if !c.solved { print("NOT SOLVED", n, method); fails += 1 }
            total += r.segs.reduce(0) { $0 + $1.moves.count }
        }
        print(n, method, "avg moves", total / 6)
    }
}
if let a = eng.algs() { print("algs", a.f2l.count, a.oll.count, a.pll.count) } else { print("FAIL algs"); fails += 1 }
for cat in eng.taskCats() {
    guard let t = eng.taskNew(cat.id) else { print("FAIL task", cat.id); fails += 1; continue }
    var done = false
    for m in t.ref { if eng.taskMove(m)?.solvedNow == true { done = true } }
    if !done { print("FAIL task solve", cat.id, t.title); fails += 1 }
}
for _ in 0..<20 {
    let scr = eng.scramble(3), str = eng.scanFromScramble(scr)
    guard let r = eng.scanSolve(str), r.ok, let back = r.scramble, eng.scanFromScramble(parseSeq(back)) == str else { print("FAIL scan"); fails += 1; continue }
    var c = NCube(3); c.seq(parseSeq(back))
    guard let sol = eng.solveSync(n: 3, method: "cfop", scramble: parseSeq(back)), sol.ok else { print("FAIL scan solve"); fails += 1; continue }
    for s in sol.segs { c.seq(s.moves) }
    if !c.solved { print("FAIL scan replay"); fails += 1 }
}
print(eng.describe("Rw'"), "| fails:", fails)
exit(fails == 0 ? 0 : 1)
