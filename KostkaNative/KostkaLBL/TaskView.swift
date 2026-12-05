import SwiftUI
import UIKit

struct UserMove: Identifiable {
    let id = UUID()
    let m: String
    let c: String
}

/// Tryb zadań: stan kostki + ocena każdego podanego ruchu.
final class TaskModel: ObservableObject {
    @Published private(set) var cats: [TaskCat] = []
    @Published private(set) var catId = "mid"
    @Published private(set) var info: TaskInfo?
    @Published private(set) var user: [UserMove] = []
    @Published private(set) var msg = ""
    @Published private(set) var msgCls = ""
    @Published private(set) var progress = 0.0
    @Published private(set) var solvedCount = 0
    @Published private(set) var cleanCount = 0
    @Published private(set) var streak = 0
    @Published private(set) var bigMove = ""
    @Published private(set) var bigDesc = ""
    @Published private(set) var busy = false

    let renderer: CubeRenderer
    private let engine = Engine.shared
    private var cube = NCube(3)
    private var shown = false
    private var queue: [(m: String, shownMove: Bool)] = []
    private var animating = false
    private var showing = false
    private var token = 0

    init(renderer: CubeRenderer) {
        self.renderer = renderer
        let d = UserDefaults.standard
        if let c = d.string(forKey: "kCat") { catId = c }
        solvedCount = d.integer(forKey: "kSolved")
        cleanCount = d.integer(forKey: "kClean")
        streak = d.integer(forKey: "kStreak")
    }

    func activate() {
        shown = true
        if cats.isEmpty {
            cats = engine.taskCats()
            if !cats.contains(where: { $0.id == catId }) { catId = cats.first?.id ?? "mid" }
            newTask()
        } else {
            // silnik trzyma stan bieżącego zadania – odtwórz go od początku
            reset()
        }
        renderer.setView(phi: 1.0, animated: true)
    }

    func deactivate() {
        shown = false
        halt()
    }

    private func halt() {
        token += 1
        queue = []
        renderer.cancelAnimation()
        animating = false
        busy = false
    }

    func setCat(_ id: String) {
        catId = id
        UserDefaults.standard.set(id, forKey: "kCat")
        newTask()
    }

    func newTask() {
        halt()
        info = engine.taskNew(catId)
        startState(showing: false, resetEngine: false)
    }

    func reset() {
        halt()
        startState(showing: false, resetEngine: true)
    }

    private func startState(showing s: Bool, resetEngine: Bool) {
        if resetEngine { engine.taskReset(showing: s) }
        showing = s
        var c = NCube(3)
        c.seq(info?.setup ?? [])
        cube = c
        user = []
        progress = 0
        msg = ""
        msgCls = ""
        bigMove = ""
        bigDesc = ""
        if shown { renderer.sync(c) }
    }

    /// Ruch podany przez użytkownika (z klawiatury ruchów).
    func move(_ m: String) {
        guard !showing, moveSpec(3, m) != nil else { return }
        queue.append((m, false))
        pump()
    }

    /// Algorytm wpisany tekstem. Zwraca false, gdy notacja jest błędna.
    func check(_ text: String) -> Bool {
        let mv = parseSeq(text.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "′", with: "'"))
        let bad = mv.filter { moveSpec(3, $0) == nil }
        if mv.isEmpty { return false }
        if !bad.isEmpty {
            msg = "Nieznane ruchy: " + bad.joined(separator: " ")
            msgCls = "bad"
            return false
        }
        guard !showing else { return false }
        for m in mv { queue.append((m, false)) }
        pump()
        return true
    }

    private func pump() {
        guard shown, !animating, !queue.isEmpty else {
            busy = animating
            return
        }
        let (m, fromShow) = queue.removeFirst()
        guard let r = engine.taskMove(m), r.ok else {
            pump()
            return
        }
        animating = true
        busy = true
        bigMove = m
        bigDesc = engine.describe(m)
        let t = token
        renderer.animate(m, on: cube, duration: fromShow ? 0.38 : 0.23) { [weak self] in
            guard let self = self, t == self.token else { return }
            self.cube.move(m)
            self.renderer.sync(self.cube)
            self.animating = false
            self.user.append(UserMove(m: m, c: r.c ?? ""))
            self.msg = r.msg ?? ""
            self.msgCls = r.cls ?? ""
            self.progress = r.progress ?? self.progress
            if r.solvedNow == true {
                self.solvedCount += 1
                if r.clean == true {
                    self.cleanCount += 1
                    self.streak += 1
                } else {
                    self.streak = 0
                }
                let d = UserDefaults.standard
                d.set(self.solvedCount, forKey: "kSolved")
                d.set(self.cleanCount, forKey: "kClean")
                d.set(self.streak, forKey: "kStreak")
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            self.pump()
        }
    }

    func undo() {
        guard !animating, !showing, !user.isEmpty, let r = engine.taskUndo(), r.ok, let inv = r.move else { return }
        animating = true
        busy = true
        let t = token
        renderer.animate(inv, on: cube, duration: 0.2) { [weak self] in
            guard let self = self, t == self.token else { return }
            self.cube.move(inv)
            self.renderer.sync(self.cube)
            self.animating = false
            self.busy = false
            self.user.removeLast()
            self.msg = r.msg ?? ""
            self.msgCls = ""
            self.progress = r.progress ?? self.progress
        }
    }

    func hint() {
        msg = engine.taskHint()
        msgCls = "warn"
    }

    /// Pokazuje wzorcowe rozwiązanie ruch po ruchu.
    func showReference() {
        guard let info = info else { return }
        halt()
        startState(showing: true, resetEngine: true)
        msg = "Rozwiązanie wzorcowe: " + info.ref.joined(separator: " ")
        msgCls = "warn"
        for m in info.ref { queue.append((m, true)) }
        pump()
    }

    /// Animuje mieszanie od ułożonej kostki do stanu zadania.
    func playSetup() {
        guard let info = info else { return }
        halt()
        var c = NCube(3)
        cube = c
        renderer.sync(c)
        user = []
        msg = "Mieszanie od ułożonej kostki…"
        msgCls = ""
        busy = true
        let t = token
        func run(_ i: Int) {
            if i >= info.setup.count {
                self.reset()
                self.msg = "Gotowe – to jest stan zadania. Twoja kolej!"
                return
            }
            let m = info.setup[i]
            self.bigMove = m
            self.bigDesc = self.engine.describe(m)
            self.renderer.animate(m, on: c, duration: 0.3) { [weak self] in
                guard let self = self, t == self.token else { return }
                c.move(m)
                self.cube = c
                self.renderer.sync(c)
                run(i + 1)
            }
        }
        run(0)
    }
}

struct TaskBig: View {
    @ObservedObject var model: TaskModel
    let mini: Bool

    var body: some View {
        BigMoveView(move: model.bigMove, desc: model.bigDesc, active: model.busy, mini: mini)
    }
}

struct TaskPanel: View {
    @ObservedObject var model: TaskModel
    @State private var text = ""

    private let main: [String] = ["R", "L", "U", "D", "F", "B", "R'", "L'", "U'", "D'", "F'", "B'", "R2", "L2", "U2", "D2", "F2", "B2"]
    private let extra: [String] = ["M", "E", "S", "r", "l", "u", "M'", "E'", "S'", "r'", "l'", "u'", "M2", "E2", "S2", "f", "f'", "d",
                                   "x", "y", "z", "x'", "y'", "z'"]
    private let cols = Array(repeating: GridItem(.flexible(), spacing: 5), count: 6)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                sectionLabel("RODZAJ ZADANIA (KOSTKA 3×3)")
                Menu {
                    ForEach(model.cats) { c in
                        Button(c.name) { model.setCat(c.id) }
                    }
                } label: {
                    HStack {
                        Text(model.cats.first { $0.id == model.catId }?.name ?? "Wybierz")
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(11)
                    .background(Theme.card2)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if let t = model.info {
                    Card {
                        sectionLabel(t.kind.uppercased())
                        Text(t.title).font(.title3.weight(.bold))
                        Text("🎯 " + t.goal).font(.subheadline)
                        sectionLabel("POMIESZANIE OD UŁOŻONEJ KOSTKI (ŻÓŁTY U GÓRY, ZIELONY Z PRZODU)")
                        Text(t.setup.joined(separator: " "))
                            .font(.system(.body, design: .monospaced).weight(.semibold))
                            .foregroundColor(Theme.accent)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .textSelection(.enabled)
                        HStack {
                            Button(action: { model.playSetup() }) { Label("Pokaż mieszanie", systemImage: "play.fill") }
                                .buttonStyle(.bordered)
                            Button(action: { model.newTask() }) { Text("Nowe zadanie").fontWeight(.bold) }
                                .buttonStyle(.borderedProminent)
                                .foregroundColor(.black)
                        }
                        .tint(Theme.accent)
                    }
                }
                Card {
                    sectionLabel("TWOJE RUCHY")
                    if model.user.isEmpty {
                        Text("Stuknij ruchy poniżej lub wpisz algorytm.").font(.caption).foregroundColor(Theme.muted)
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 5) {
                                    ForEach(model.user) { u in
                                        MoveChip(text: u.m, bg: chipBg(u.c), fg: chipFg(u.c)).id(u.id)
                                    }
                                }
                            }
                            .onChange(of: model.user.count) { _ in
                                if let last = model.user.last { withAnimation { proxy.scrollTo(last.id, anchor: .trailing) } }
                            }
                        }
                    }
                    if !model.msg.isEmpty {
                        Text(model.msg).font(.caption).foregroundColor(msgColor)
                    }
                    ProgressView(value: model.progress).tint(Theme.green)
                    HStack(spacing: 6) {
                        tool("Cofnij", "arrow.uturn.backward") { model.undo() }
                        tool("Podpowiedź", "lightbulb.fill") { model.hint() }
                        tool("Wzorzec", "eye.fill") { model.showReference() }
                        tool("Od nowa", "arrow.counterclockwise") { model.reset() }
                    }
                    LazyVGrid(columns: cols, spacing: 5) {
                        ForEach(main, id: \.self) { m in pad(m) }
                    }
                    DisclosureGroup("Więcej ruchów (M, r, x, y…)") {
                        LazyVGrid(columns: cols, spacing: 5) {
                            ForEach(extra, id: \.self) { m in pad(m) }
                        }
                        .padding(.top, 6)
                    }
                    .font(.subheadline)
                    .tint(.white)
                    HStack {
                        TextField("np. R U R' U'", text: $text)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .font(.system(.body, design: .monospaced))
                            .padding(8)
                            .background(Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Button("Sprawdź") {
                            if model.check(text) { text = "" }
                        }
                        .buttonStyle(.bordered)
                        .tint(Theme.accent)
                    }
                }
                Text("Rozwiązane: \(model.solvedCount) · Bez podpowiedzi: \(model.cleanCount) · Seria: \(model.streak)")
                    .font(.caption)
                    .foregroundColor(Theme.muted)
            }
            .padding(14)
        }
        .background(Theme.bg)
    }

    private var msgColor: Color {
        switch model.msgCls {
        case "good": return Theme.green
        case "bad": return Color(red: 1, green: 0.42, blue: 0.42)
        case "warn": return .orange
        default: return Theme.muted
        }
    }

    private func chipBg(_ c: String) -> Color {
        switch c {
        case "ok": return Color(red: 0.12, green: 0.23, blue: 0.18)
        case "off": return Color(red: 0.23, green: 0.165, blue: 0.08)
        default: return Theme.card2
        }
    }

    private func chipFg(_ c: String) -> Color {
        switch c {
        case "ok": return Theme.green
        case "off": return .orange
        case "rot", "shown": return Theme.purple
        default: return .white
        }
    }

    private func pad(_ m: String) -> some View {
        Button(action: { model.move(m) }) {
            Text(m)
                .font(.system(.body, design: .monospaced).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Theme.card2)
                .foregroundColor(isRotation(m) ? Theme.purple : .white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func tool(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.subheadline)
                Text(title).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Theme.card2)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}
