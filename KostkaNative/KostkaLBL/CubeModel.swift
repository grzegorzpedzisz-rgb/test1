import Foundation
import SwiftUI
import UIKit

struct FlatMove {
    let m: String
    let seg: Int
    let j: Int
}

/// Stan aplikacji: pomieszanie, rozwiązanie, aktualna pozycja i odtwarzanie.
final class CubeModel: ObservableObject {
    @Published private(set) var scramble: [String] = []
    @Published private(set) var segs: [Segment] = []
    @Published private(set) var pos = 0
    @Published private(set) var playing = false
    @Published private(set) var animating = false
    @Published private(set) var loading = false
    @Published private(set) var bigMove = "–"
    @Published private(set) var n = 3
    @Published private(set) var method = "lbl"
    @Published private(set) var stages: [StageInfo] = []
    @Published private(set) var failed = false
    @Published private(set) var scanned = false
    @Published private(set) var bigDesc = ""
    @Published var speed: Double = 0.45 {
        didSet { UserDefaults.standard.set(speed, forKey: "speed") }
    }
    @Published var stopAfterStep = true {
        didSet { UserDefaults.standard.set(stopAfterStep, forKey: "stopAfterStep") }
    }
    @Published var showLabels = true {
        didSet {
            renderer.setLabelsVisible(showLabels)
            UserDefaults.standard.set(showLabels, forKey: "showLabels")
        }
    }

    let renderer: CubeRenderer
    private let engine = Engine.shared
    private(set) var flat: [FlatMove] = []
    private var startCube = NCube(3)
    private var cube = NCube(3)
    private var loadToken = 0
    private var loadingFirst = true
    var active = true
    private var playToken = 0
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    init(renderer: CubeRenderer) {
        self.renderer = renderer
        let d = UserDefaults.standard
        let sn = d.integer(forKey: "size")
        if (2...5).contains(sn) { n = sn }
        if d.string(forKey: "method") == "cfop" { method = "cfop" }
        scanned = d.bool(forKey: "scanned")
        if d.object(forKey: "speed") != nil { speed = d.double(forKey: "speed") }
        if d.object(forKey: "stopAfterStep") != nil { stopAfterStep = d.bool(forKey: "stopAfterStep") }
        if d.object(forKey: "showLabels") != nil { showLabels = d.bool(forKey: "showLabels") }
        renderer.setLabelsVisible(showLabels)

        let saved = d.string(forKey: "scramble").map(parseSeq) ?? []
        let savedPos = d.integer(forKey: "pos")
        let size = n
        let valid = !saved.isEmpty && d.string(forKey: "scrambleFor") == "\(n)-\(method)" && saved.allSatisfy { moveSpec(size, $0) != nil }
        load(valid ? saved : engine.scramble(n), at: valid ? savedPos : 0)
    }

    // MARK: Pochodne

    var total: Int { flat.count }
    var finished: Bool { !flat.isEmpty && pos >= flat.count }

    var curSegIndex: Int {
        if pos < flat.count { return flat[pos].seg }
        return max(0, segs.count - 1)
    }

    var currentSegment: Segment? {
        segs.isEmpty ? nil : segs[curSegIndex]
    }

    var stageCount: Int { stages.count }

    /// 1...stageCount, albo stageCount + 1 gdy ułożona.
    var stage: Int {
        if finished { return stageCount + 1 }
        return currentSegment?.stage ?? 1
    }

    var methodName: String {
        let m = method == "cfop" ? "Fridrich (CFOP)" : "LBL (warstwami)"
        if n == 2 { return "metoda warstwowa" }
        return n >= 4 ? "redukcja + " + m : m
    }

    func setSize(_ v: Int) {
        guard v != n, !loading else { return }
        n = v
        UserDefaults.standard.set(v, forKey: "size")
        load(engine.scramble(v))
    }

    func setMethod(_ v: String) {
        guard v != method, !loading else { return }
        method = v
        UserDefaults.standard.set(v, forKey: "method")
        load(scramble, scanned: scanned)
    }

    /// Wywoływane przy powrocie na zakładkę „Nauka”.
    func activate() {
        active = true
        renderer.sync(cube)
        afterPositionChange()
    }

    func deactivate() {
        setPlaying(false)
        renderer.cancelAnimation()
        animating = false
        active = false
    }

    // MARK: Ładowanie

    /// Ładuje stan odczytany skanerem (kostka 3×3).
    func loadScanned(_ scr: [String], method m: String) {
        n = 3
        method = m
        let d = UserDefaults.standard
        d.set(3, forKey: "size")
        d.set(m, forKey: "method")
        load(scr, scanned: true)
    }

    func load(_ scr: [String], at startPos: Int = 0, scanned sc: Bool? = nil) {
        if let sc = sc ?? (startPos == 0 && !loadingFirst ? false : nil) {
            scanned = sc
            UserDefaults.standard.set(sc, forKey: "scanned")
        }
        loadingFirst = false
        setPlaying(false)
        renderer.cancelAnimation()
        animating = false
        loading = true
        loadToken += 1
        let token = loadToken
        let size = n
        var start = NCube(size)
        start.seq(scr)
        scramble = scr
        startCube = start
        cube = start
        if active { renderer.sync(start) }
        engine.solve(n: size, method: method, scramble: scr) { [weak self] result in
            guard let self = self, token == self.loadToken else { return }
            var segs = result?.segs ?? []
            var flat: [FlatMove] = []
            for i in segs.indices {
                segs[i].start = flat.count
                for (j, m) in segs[i].moves.enumerated() {
                    flat.append(FlatMove(m: m, seg: i, j: j))
                }
            }
            self.failed = !(result?.ok ?? false)
            self.stages = result?.stages ?? []
            self.segs = segs
            self.flat = flat
            self.loading = false
            UserDefaults.standard.set(scr.joined(separator: " "), forKey: "scramble")
            UserDefaults.standard.set("\(size)-\(self.method)", forKey: "scrambleFor")
            self.jumpTo(startPos)
        }
    }

    func newScramble() {
        load(engine.scramble(n))
    }

    /// Zwraca komunikat błędu albo nil, gdy się udało.
    func useCustom(_ raw: String) -> String? {
        let cleaned = raw.replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "`", with: "'")
            .replacingOccurrences(of: "´", with: "'")
            .replacingOccurrences(of: "′", with: "'")
        let mv = parseSeq(cleaned)
        let size = n
        let valid = !mv.isEmpty && mv.allSatisfy { moveSpec(size, $0) != nil && !isRotation($0) }
        if !valid {
            return "Nieprawidłowa notacja dla kostki \(n)×\(n). Przykład: R U2 F' L D2 B" + (n >= 4 ? " Rw Uw'" : "") + "."
        }
        load(mv)
        return nil
    }

    // MARK: Nawigacja

    func jumpTo(_ p: Int) {
        renderer.cancelAnimation()
        animating = false
        pos = max(0, min(flat.count, p))
        var c = startCube
        for i in 0..<pos { c.move(flat[i].m) }
        cube = c
        if active { renderer.sync(cube) }
        afterPositionChange()
    }

    func restart() {
        setPlaying(false)
        jumpTo(0)
    }

    func togglePlay() {
        if animating {
            setPlaying(!playing)
            return
        }
        if finished { jumpTo(0) }
        setPlaying(!playing)
        if playing { continuePlayback() }
    }

    func stepForward() {
        setPlaying(false)
        if !animating && pos < flat.count { startAnim(flat[pos].m, back: false) }
    }

    func stepBack() {
        setPlaying(false)
        if !animating && pos > 0 { startAnim(flat[pos - 1].m, back: true) }
    }

    func nextSegment() {
        setPlaying(false)
        if animating || segs.isEmpty { return }
        let ni = curSegIndex + 1
        jumpTo(ni < segs.count ? segs[ni].start : flat.count)
    }

    func prevSegment() {
        setPlaying(false)
        if animating || segs.isEmpty { return }
        let si = curSegIndex
        if finished {
            jumpTo(segs[segs.count - 1].start)
        } else if pos > segs[si].start {
            jumpTo(segs[si].start)
        } else if si > 0 {
            jumpTo(segs[si - 1].start)
        }
    }

    func jumpToStage(_ st: Int) {
        setPlaying(false)
        if let s = segs.first(where: { $0.stage == st }) {
            jumpTo(s.start)
        } else if let n = segs.first(where: { $0.stage > st }) {
            jumpTo(n.start)
        } else {
            jumpTo(flat.count)
        }
    }

    func jumpToSegment(_ i: Int, move j: Int = 0) {
        setPlaying(false)
        guard segs.indices.contains(i) else { return }
        jumpTo(segs[i].start + j)
    }

    // MARK: Odtwarzanie

    private var moveDuration: Double {
        1.4 * pow(0.12 / 1.4, speed)
    }

    private func setPlaying(_ v: Bool) {
        playing = v
        playToken += 1
    }

    private func startAnim(_ m: String, back: Bool) {
        let mv = back ? invMove(m) : m
        let half = mv.hasSuffix("2") || mv.hasSuffix("2'")
        animating = true
        bigMove = mv
        bigDesc = engine.describe(mv) + (back ? " (cofanie)" : "")
        let dur = moveDuration * (half ? 1.45 : 1)
        renderer.animate(mv, on: cube, duration: dur) { [weak self] in
            self?.endAnim(mv, back: back)
        }
    }

    private func endAnim(_ mv: String, back: Bool) {
        cube.move(mv)
        pos += back ? -1 : 1
        renderer.sync(cube)
        animating = false
        haptic.impactOccurred(intensity: 0.6)
        afterPositionChange()
        if finished && !back {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        guard playing else { return }
        let d = moveDuration
        if pos >= flat.count {
            setPlaying(false)
        } else if pos > 0 && flat[pos].seg != flat[pos - 1].seg {
            if stopAfterStep {
                setPlaying(false)
            } else {
                schedule(after: d * 1.6 + 0.25)
            }
        } else {
            schedule(after: d * 0.25)
        }
    }

    private func schedule(after delay: Double) {
        let token = playToken
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, token == self.playToken, self.playing else { return }
            self.continuePlayback()
        }
    }

    private func continuePlayback() {
        guard playing, !animating else { return }
        if pos >= flat.count {
            setPlaying(false)
        } else {
            startAnim(flat[pos].m, back: false)
        }
    }

    private func afterPositionChange() {
        UserDefaults.standard.set(pos, forKey: "pos")
        if finished {
            bigMove = "✔"
            bigDesc = "ułożona!"
        } else if pos < flat.count {
            bigMove = flat[pos].m
            bigDesc = "następny: " + engine.describe(flat[pos].m)
        } else {
            bigMove = ""
            bigDesc = ""
        }
        guard active else { return }
        // Biały krzyż i pierwszą warstwę oglądamy od dołu; środki i krawędzie dużych kostek – standardowo.
        let big = n >= 4
        let s3 = big ? stage - 2 : stage
        var phi: Float = 1.0
        if big && stage <= 2 { phi = 1.0 }
        else if n >= 3 && method == "cfop" { phi = s3 == 1 ? 2.05 : (s3 == 2 ? 1.25 : 1.0) }
        else if n == 2 { phi = s3 == 1 ? 2.05 : 1.0 }
        else { phi = s3 <= 2 ? 2.05 : 1.0 }
        if finished { phi = 1.0 }
        renderer.setView(phi: phi, animated: true)
    }
}
