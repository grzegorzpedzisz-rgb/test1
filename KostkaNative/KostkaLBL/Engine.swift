import Foundation
import JavaScriptCore

// MARK: - Dane z silnika

struct Segment: Identifiable, Decodable {
    let id = UUID()
    let stage: Int
    let label: String
    let moves: [String]
    let alg: String?
    let caseName: String?
    let reps: Int
    let parity: Bool
    var start: Int = 0

    private enum CodingKeys: String, CodingKey {
        case stage, label, moves, alg, caseName, reps, parity
    }
}

struct StageInfo: Decodable {
    let title: String
    let goal: String
    let tip: String
    let alg: String?
}

struct SolveResult: Decodable {
    let ok: Bool
    let stages: [StageInfo]
    let segs: [Segment]
}

struct AlgCase: Decodable, Identifiable {
    var id: String { name }
    let name: String
    let alg: String
    let setup: String
    let pic: String
    let desc: String
}

struct AlgSet: Decodable {
    let f2l: [AlgCase]
    let oll: [AlgCase]
    let pll: [AlgCase]
}

struct TaskCat: Decodable, Identifiable {
    let id: String
    let name: String
}

struct TaskInfo: Decodable {
    let kind: String
    let title: String
    let goal: String
    let setup: [String]
    let ref: [String]
}

struct TaskMoveResult: Decodable {
    let ok: Bool
    let c: String?
    let msg: String?
    let cls: String?
    let solvedNow: Bool?
    let clean: Bool?
    let progress: Double?
    let move: String?
}

struct ScanResult: Decodable {
    let ok: Bool
    let err: String?
    let scramble: String?
}

// MARK: - Silnik (solvery i zadania w JavaScriptCore)

/// Logika układania (LBL, Fridrich, redukcja 4×4/5×5, zadania) działa w osadzonym skrypcie engine.js.
final class Engine {
    static let shared = Engine(source: {
        guard let url = Bundle.main.url(forResource: "engine", withExtension: "js"),
              let s = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return s
    }())

    private let queue = DispatchQueue(label: "kostka.engine", qos: .userInitiated)
    private var ctx: JSContext!
    private var api: JSValue!
    private var descCache: [String: String] = [:]
    private(set) var lastError: String?

    init(source: String) {
        queue.sync {
            ctx = JSContext()
            ctx.exceptionHandler = { [weak self] _, e in self?.lastError = e?.toString() }
            ctx.evaluateScript(source)
            api = ctx.objectForKeyedSubscript("API")
        }
    }

    private func callSync(_ fn: String, _ args: [Any]) -> String {
        queue.sync { self.api.invokeMethod(fn, withArguments: args)?.toString() ?? "" }
    }

    private func decode<T: Decodable>(_ type: T.Type, _ s: String) -> T? {
        guard let d = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: d)
    }

    func scramble(_ n: Int) -> [String] {
        parseSeq(callSync("scramble", [n]))
    }

    func solveSync(n: Int, method: String, scramble: [String]) -> SolveResult? {
        decode(SolveResult.self, callSync("solve", [n, method, scramble.joined(separator: " ")]))
    }

    func solve(n: Int, method: String, scramble: [String], completion: @escaping (SolveResult?) -> Void) {
        queue.async {
            let s = self.api.invokeMethod("solve", withArguments: [n, method, scramble.joined(separator: " ")])?.toString() ?? ""
            let r = self.decode(SolveResult.self, s)
            DispatchQueue.main.async { completion(r) }
        }
    }

    func describe(_ m: String) -> String {
        if let d = descCache[m] { return d }
        let d = callSync("describe", [m])
        descCache[m] = d
        return d
    }

    func algs() -> AlgSet? { decode(AlgSet.self, callSync("algs", [])) }
    func taskCats() -> [TaskCat] { decode([TaskCat].self, callSync("taskCats", [])) ?? [] }
    func taskNew(_ id: String) -> TaskInfo? { decode(TaskInfo.self, callSync("taskNew", [id])) }
    func taskReset(showing: Bool) { _ = callSync("taskReset", [showing]) }
    func taskMove(_ m: String) -> TaskMoveResult? { decode(TaskMoveResult.self, callSync("taskMove", [m])) }
    func taskUndo() -> TaskMoveResult? { decode(TaskMoveResult.self, callSync("taskUndo", [])) }
    func taskHint() -> String { callSync("taskHint", []) }
    func scanSolve(_ facelets: String) -> ScanResult? { decode(ScanResult.self, callSync("scanSolve", [facelets])) }
    func scanFromScramble(_ scr: [String]) -> String { callSync("scanFromScramble", [scr.joined(separator: " ")]) }
}
