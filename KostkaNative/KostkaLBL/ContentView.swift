import SwiftUI
import SceneKit

// MARK: - Kolory interfejsu

enum Theme {
    static let bg = Color(red: 0.059, green: 0.067, blue: 0.082)
    static let card = Color(red: 0.10, green: 0.11, blue: 0.135)
    static let card2 = Color(red: 0.14, green: 0.155, blue: 0.19)
    static let muted = Color(white: 0.62)
    static let accent = Color(red: 1.0, green: 0.78, blue: 0.2)
    static let green = Color(red: 0.25, green: 0.78, blue: 0.45)
    static let purple = Color(red: 0.70, green: 0.55, blue: 1.0)
}

// MARK: - Widok SceneKit

struct CubeSceneView: UIViewRepresentable {
    let renderer: CubeRenderer

    func makeCoordinator() -> Coordinator {
        Coordinator(renderer: renderer)
    }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = renderer.scene
        v.pointOfView = renderer.cameraNode
        v.backgroundColor = CubeRenderer.background
        v.antialiasingMode = .none
        v.allowsCameraControl = false
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        v.addGestureRecognizer(pan)
        let dbl = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTap))
        dbl.numberOfTapsRequired = 2
        v.addGestureRecognizer(dbl)
        return v
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    final class Coordinator: NSObject {
        let renderer: CubeRenderer
        private var last = CGPoint.zero

        init(renderer: CubeRenderer) {
            self.renderer = renderer
        }

        @objc func pan(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            if g.state == .began { last = .zero }
            renderer.orbit(dx: Float(t.x - last.x), dy: Float(t.y - last.y))
            last = t
        }

        @objc func doubleTap() {
            renderer.resetCamera()
        }
    }
}

// MARK: - Stan aplikacji i zakładki

enum AppTab: String, CaseIterable {
    case learn, timer, task, algs, scan

    var title: String {
        switch self {
        case .learn: return "Nauka"
        case .timer: return "Timer"
        case .task: return "Zadania"
        case .algs: return "Algorytmy"
        case .scan: return "Skaner"
        }
    }

    var icon: String {
        switch self {
        case .learn: return "graduationcap.fill"
        case .timer: return "stopwatch.fill"
        case .task: return "puzzlepiece.fill"
        case .algs: return "books.vertical.fill"
        case .scan: return "camera.viewfinder"
        }
    }
}

final class AppState: ObservableObject {
    let renderer = CubeRenderer()
    let learn: CubeModel
    let timer: TimerModel
    let task: TaskModel
    let algs: AlgModel
    let scan = ScanModel()
    @Published private(set) var tab: AppTab = .learn

    init() {
        learn = CubeModel(renderer: renderer)
        timer = TimerModel(renderer: renderer)
        task = TaskModel(renderer: renderer)
        algs = AlgModel(renderer: renderer)
        scan.onShow3D = { [weak self] scr, method in
            guard let self = self else { return }
            self.learn.loadScanned(scr, method: method)
            self.select(.learn)
        }
        // Opcjonalna zakładka startowa (argument uruchomienia: -startTab timer|task|algs).
        if let s = UserDefaults.standard.string(forKey: "startTab"), let t = AppTab(rawValue: s) {
            DispatchQueue.main.async { self.select(t) }
        }
    }

    func select(_ t: AppTab) {
        guard t != tab, !timer.isActive else { return }
        switch tab {
        case .learn: learn.deactivate()
        case .timer: timer.deactivate()
        case .task: task.deactivate()
        case .algs: algs.deactivate()
        case .scan: scan.deactivate()
        }
        tab = t
        switch t {
        case .learn: learn.activate()
        case .timer: timer.activate()
        case .task: task.activate()
        case .algs: algs.activate()
        case .scan: scan.activate()
        }
    }
}

// MARK: - Główny widok

struct ContentView: View {
    @StateObject private var app = AppState()
    @AppStorage("mini") private var mini = false

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            Group {
                if landscape {
                    HStack(spacing: 0) {
                        stage
                            .frame(width: mini ? 300 : nil)
                        VStack(spacing: 0) {
                            tabBar
                            panel
                        }
                        .frame(width: mini ? nil : min(440, geo.size.width * 0.48))
                    }
                } else {
                    VStack(spacing: 0) {
                        stage
                            .frame(height: geo.size.height * (mini ? 0.24 : (app.tab == .timer ? 0.34 : 0.50)))
                        tabBar
                        panel
                    }
                }
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .overlay(TimerOverlay(model: app.timer))
        .preferredColorScheme(.dark)
    }

    private var stage: some View {
        VStack(spacing: 0) {
            CubeSceneView(renderer: app.renderer)
                .overlay {
                    if app.tab == .scan { ScanStage(model: app.scan) }
                }
                .overlay(alignment: .topLeading) {
                    Group {
                        switch app.tab {
                        case .learn: LearnBig(model: app.learn, mini: mini)
                        case .task: TaskBig(model: app.task, mini: mini)
                        case .algs: AlgBig(model: app.algs, mini: mini)
                        case .timer, .scan: EmptyView()
                        }
                    }
                    .padding(.top, 8)
                    .padding(.leading, 10)
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .topTrailing) {
                    Button(action: { withAnimation(.easeInOut(duration: 0.25)) { mini.toggle() } }) {
                        Image(systemName: mini ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
                            .font(.subheadline.weight(.bold))
                            .frame(width: 36, height: 32)
                            .background(Theme.card2.opacity(0.85))
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .accessibilityLabel(mini ? "Powiększ kostkę" : "Zmniejsz kostkę")
                    .padding(8)
                }
            switch app.tab {
            case .learn: ControlsView(model: app.learn)
            case .algs: AlgControls(model: app.algs)
            default: EmptyView()
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Button(action: { app.select(t) }) {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.subheadline)
                        Text(t.title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundColor(app.tab == t ? Theme.accent : Theme.muted)
                    .overlay(Rectangle().frame(height: 3).foregroundColor(app.tab == t ? Theme.accent : .clear), alignment: .bottom)
                }
            }
        }
        .background(Theme.card)
    }

    @ViewBuilder private var panel: some View {
        switch app.tab {
        case .learn: PanelView(model: app.learn)
        case .timer: TimerPanel(model: app.timer)
        case .task: TaskPanel(model: app.task)
        case .algs: AlgsPanel(model: app.algs)
        case .scan: ScanPanel(model: app.scan)
        }
    }
}

struct LearnBig: View {
    @ObservedObject var model: CubeModel
    let mini: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BigMoveView(move: model.bigMove, desc: model.bigDesc, active: model.animating, mini: mini)
            if model.loading {
                ProgressView("Liczę rozwiązanie…")
                    .padding(10)
                    .background(Theme.card.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

/// Przełącznik segmentowy w stylu aplikacji.
struct SegPicker<T: Hashable>: View {
    let items: [(T, String)]
    let selected: T
    var disabled: Bool = false
    let action: (T) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(items, id: \.0) { item in
                Button(action: { action(item.0) }) {
                    Text(item.1)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(item.0 == selected ? Theme.card2 : Color.clear)
                        .foregroundColor(item.0 == selected ? .white : Theme.muted)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(3)
        .background(Color.black.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .opacity(disabled ? 0.4 : 1)
        .disabled(disabled)
    }
}

func sectionLabel(_ s: String) -> some View {
    Text(s).font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
}

/// Chipy ruchów (zawijane w wiersze).
struct MoveChip: View {
    let text: String
    let bg: Color
    let fg: Color

    var body: some View {
        Text(text)
            .font(.system(.body, design: .monospaced).weight(.bold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(bg)
            .foregroundColor(fg)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Duży ruch nad kostką

struct BigMoveView: View {
    let move: String
    let desc: String
    let active: Bool
    var mini: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(move)
                .font(.system(size: mini ? 22 : 32, weight: .heavy, design: .rounded))
                .foregroundColor(active ? Theme.accent : .white)
                .monospacedDigit()
            if !mini && !desc.isEmpty {
                Text(desc)
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                    .lineLimit(2)
                    .frame(maxWidth: 190, alignment: .leading)
            }
        }
        .opacity(move.isEmpty ? 0 : 1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .animation(.easeOut(duration: 0.15), value: move)
    }
}

// MARK: - Przyciski odtwarzania

struct ControlsView: View {
    @ObservedObject var model: CubeModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ctl("backward.end.alt.fill") { model.prevSegment() }
                ctl("chevron.backward") { model.stepBack() }
                Button(action: { model.togglePlay() }) {
                    Image(systemName: model.playing ? "pause.fill" : "play.fill")
                        .font(.title2.weight(.bold))
                        .frame(width: 64, height: 46)
                        .background(Theme.accent)
                        .foregroundColor(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                ctl("chevron.forward") { model.stepForward() }
                ctl("forward.end.alt.fill") { model.nextSegment() }
            }
            HStack(spacing: 8) {
                Image(systemName: "tortoise.fill").foregroundColor(Theme.muted)
                Slider(value: $model.speed, in: 0...1)
                    .tint(Theme.accent)
                Image(systemName: "hare.fill").foregroundColor(Theme.muted)
            }
            .padding(.horizontal, 24)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Theme.card)
    }

    private func ctl(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline)
                .frame(width: 48, height: 42)
                .background(Theme.card2)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .disabled(model.loading)
    }
}

// MARK: - Panel z opisem

struct PanelView: View {
    @ObservedObject var model: CubeModel
    @State private var custom = ""
    @State private var msg: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                sectionLabel("KOSTKA")
                SegPicker(items: [(2, "2×2"), (3, "3×3"), (4, "4×4"), (5, "5×5")], selected: model.n, disabled: model.loading) { model.setSize($0) }
                sectionLabel("METODA")
                SegPicker(items: [("lbl", "LBL (warstwami)"), ("cfop", "Fridrich (CFOP)")], selected: model.n == 2 ? "lbl" : model.method,
                          disabled: model.loading || model.n == 2) { model.setMethod($0) }
                if model.failed {
                    Card { Text("Nie udało się policzyć rozwiązania dla tego pomieszania. Wylosuj nowe.").font(.subheadline) }
                }
                chips
                stageCard
                currentCard
                scrambleCard
                solutionCard
                notationCard
            }
            .padding(14)
        }
        .background(Theme.bg)
    }

    // Kółka etapów
    private var chips: some View {
        HStack(spacing: 6) {
            ForEach(Array(model.stages.indices), id: \.self) { idx in
                let i = idx + 1
                let st = model.stage
                Button(action: { model.jumpToStage(i) }) {
                    Text("\(i)")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: 34, minHeight: 34)
                        .background(i < st ? Theme.green : (i == st ? Theme.accent : Theme.card2))
                        .foregroundColor(i <= st ? .black : .white)
                        .clipShape(Circle())
                }
                .accessibilityLabel(model.stages[idx].title)
            }
        }
    }

    private var stageCard: some View {
        Card {
            if model.stages.isEmpty {
                Text(model.loading ? "⏳ Obliczam rozwiązanie…" : "Brak rozwiązania").font(.headline)
            } else if model.stage > model.stageCount {
                Text("🎉 Ułożona!").font(.title2.weight(.bold))
                Text(md("Kostka \(model.n)×\(model.n) ułożona w **\(model.total)** ruchach (\(model.methodName)). Wylosuj nowe pomieszanie i spróbuj sam – zatrzymuj animację i powtarzaj ruchy na prawdziwej kostce."))
                    .font(.subheadline)
            } else {
                let s = model.stages[model.stage - 1]
                Text("ETAP \(model.stage) Z \(model.stageCount)").font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
                Text(s.title).font(.title2.weight(.bold))
                Text(md("🎯 " + s.goal)).font(.subheadline)
                if let alg = stageAlg(s) {
                    Text(alg)
                        .font(.system(.body, design: .monospaced).weight(.semibold))
                        .foregroundColor(Theme.accent)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .textSelection(.enabled)
                }
                Text(md("💡 " + s.tip)).font(.subheadline).foregroundColor(Color(white: 0.85))
            }
        }
    }

    /// Algorytm pokazywany na karcie etapu: stały dla etapu albo właściwy dla bieżącego kroku.
    private func stageAlg(_ s: StageInfo) -> String? {
        guard let seg = model.currentSegment else { return s.alg }
        let big = model.n >= 4
        if big, let a = seg.alg, model.stage <= 2 || seg.parity { return a }
        if let a = s.alg { return a }
        if let name = seg.caseName, let a = seg.alg { return name + ": " + a }
        let s3 = big ? model.stage - 2 : model.stage
        if model.method == "cfop", model.n >= 3, s3 == 2 { return seg.alg }
        return nil
    }

    private var currentCard: some View {
        Card {
            Text("TERAZ").font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            if model.finished {
                Text("Koniec – kostka ułożona ✔").font(.headline)
            } else if let seg = model.currentSegment {
                Text(seg.label).font(.headline)
                MovesStrip(model: model, seg: seg, segIndex: model.curSegIndex)
            }
            ProgressView(value: Double(model.pos), total: Double(max(1, model.total)))
                .tint(Theme.accent)
            Text("Ruch \(model.pos) / \(model.total)").font(.caption).foregroundColor(Theme.muted)
        }
    }

    private var scrambleCard: some View {
        Card {
            Text("POMIESZANIE").font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            if model.scanned {
                Text("📷 Zeskanowana kostka – stan odczytany aparatem.").font(.subheadline)
            } else {
                Text(model.scramble.joined(separator: " "))
                    .font(.system(.subheadline, design: .monospaced))
                    .textSelection(.enabled)
            }
            HStack {
                Button(action: { model.newScramble() }) {
                    Label("Nowe pomieszanie", systemImage: "dice.fill")
                }
                .buttonStyle(.bordered)
                Button(action: { model.restart() }) {
                    Label("Od początku", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
            }
            .tint(Theme.accent)
            DisclosureGroup("Wpisz własne pomieszanie") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(md("Trzymaj kostkę: **żółty środek u góry, zielony z przodu**. Wpisz ruchy, np. `R U2 F' L D2 B`."))
                        .font(.caption).foregroundColor(Theme.muted)
                    TextField("R U R' F2 D L' …", text: $custom)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .font(.system(.body, design: .monospaced))
                        .padding(8)
                        .background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button("Użyj") {
                        msg = model.useCustom(custom)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .foregroundColor(.black)
                    if let msg = msg {
                        Text(msg).font(.caption).foregroundColor(.red)
                    }
                }
                .padding(.top, 6)
            }
            .tint(.white)
            Toggle("Zatrzymuj po każdym kroku", isOn: $model.stopAfterStep)
                .tint(Theme.accent)
            Toggle("Pokaż litery ścian (U, F, R…)", isOn: $model.showLabels)
                .tint(Theme.accent)
        }
    }

    private var solutionCard: some View {
        Card {
            DisclosureGroup("📋 Całe rozwiązanie (stuknij krok, by przeskoczyć)") {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(model.segs.enumerated()), id: \.element.id) { i, s in
                        if i == 0 || model.segs[i - 1].stage != s.stage {
                            Text("\(s.stage). \(model.stages.indices.contains(s.stage - 1) ? model.stages[s.stage - 1].title : "")")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(Theme.accent)
                                .padding(.top, 8)
                        }
                        Button(action: { model.jumpToSegment(i) }) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.label).font(.caption).foregroundColor(.white)
                                Text(s.moves.joined(separator: " "))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(Theme.muted)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(i == model.curSegIndex && !model.finished ? Theme.card2 : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .padding(.top, 6)
            }
            .tint(.white)
        }
    }

    private var notationCard: some View {
        Card {
            DisclosureGroup("📖 Notacja – jak czytać ruchy") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(md("Litera = ściana obracana **o 90° zgodnie z ruchem wskazówek zegara, patrząc prosto na tę ścianę**. Apostrof (′) = przeciwnie, „2” = o 180°."))
                        .font(.caption)
                    ForEach(NOTATION.indices, id: \.self) { idx in
                        let row = NOTATION[idx]
                        HStack(alignment: .top) {
                            Text(row.0)
                                .font(.system(.body, design: .monospaced).weight(.bold))
                                .foregroundColor(Theme.accent)
                                .frame(width: 70, alignment: .leading)
                            Text(row.1).font(.caption)
                        }
                    }
                }
                .padding(.top, 6)
            }
            .tint(.white)
        }
    }
}

// MARK: - Pasek ruchów bieżącego kroku

struct MovesStrip: View {
    @ObservedObject var model: CubeModel
    let seg: Segment
    let segIndex: Int

    var body: some View {
        let j = model.pos - seg.start
        let grp = seg.alg.map { parseSeq($0).count } ?? 0
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(seg.moves.enumerated()), id: \.offset) { i, m in
                        Button(action: { model.jumpToSegment(segIndex, move: i) }) {
                            (isRotation(m) ? Text(m).italic() : Text(m))
                                .font(.system(.body, design: .monospaced).weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(i == j ? Theme.accent : Theme.card2)
                                .foregroundColor(i == j ? .black : (i < j ? Theme.muted : (isRotation(m) ? Theme.purple : .white)))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .padding(.leading, (grp > 0 && seg.reps > 0 && i > 0 && i % grp == 0) ? 8 : 0)
                        .id(i)
                    }
                }
            }
            .onChange(of: model.pos) { _ in
                withAnimation { proxy.scrollTo(max(0, j), anchor: .center) }
            }
        }
    }
}

// MARK: - Karta

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
