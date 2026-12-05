import SwiftUI
import UIKit

struct TimeEntry: Codable, Identifiable {
    var id = UUID()
    let ms: Int
    /// 0 = brak kary, 2000 = +2 s, -1 = DNF
    var pen: Int
    let scr: String

    var value: Double { pen < 0 ? .infinity : Double(ms + pen) }
}

func formatTime(_ ms: Double) -> String {
    if ms == .infinity { return "DNF" }
    let s = ms / 1000
    if s < 60 { return String(format: "%.2f", s) }
    let m = Int(s / 60)
    return String(format: "%d:%05.2f", m, s - Double(m) * 60)
}

/// Timer jak na zawodach: przytrzymaj – puść = start, stuknij = stop, opcjonalna inspekcja 15 s.
final class TimerModel: ObservableObject {
    enum Phase { case idle, arming, ready, inspect, inspArming, inspReady, running }

    @Published private(set) var n = 3
    @Published private(set) var scramble: [String] = []
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var times: [TimeEntry] = []
    @Published private(set) var lastText = "0.00"
    @Published var inspection = true {
        didSet { UserDefaults.standard.set(inspection, forKey: "tInsp") }
    }

    let renderer: CubeRenderer
    private let engine = Engine.shared
    private var cube = NCube(3)
    private var shown = false
    private var hold: DispatchWorkItem?
    private var t0 = Date()
    private var insp0 = Date()
    private var justStopped = false

    init(renderer: CubeRenderer) {
        self.renderer = renderer
        let d = UserDefaults.standard
        let sn = d.integer(forKey: "tSize")
        if (2...5).contains(sn) { n = sn }
        if d.object(forKey: "tInsp") != nil { inspection = d.bool(forKey: "tInsp") }
        loadTimes()
        newScramble()
    }

    var isActive: Bool {
        phase == .running || phase == .inspect || phase == .inspArming || phase == .inspReady
    }

    var tint: Color {
        switch phase {
        case .arming, .inspArming: return .red
        case .ready, .inspReady: return Theme.green
        default: return .white
        }
    }

    func activate() {
        shown = true
        renderer.sync(cube)
        renderer.setView(phi: 1.0, animated: true)
    }

    func deactivate() { shown = false }

    func setSize(_ v: Int) {
        guard !isActive, v != n else { return }
        n = v
        UserDefaults.standard.set(v, forKey: "tSize")
        loadTimes()
        newScramble()
    }

    func newScramble() {
        guard !isActive else { return }
        scramble = engine.scramble(n)
        var c = NCube(n)
        c.seq(scramble)
        cube = c
        if shown { renderer.sync(c) }
    }

    private func loadTimes() {
        if let d = UserDefaults.standard.data(forKey: "times\(n)"), let t = try? JSONDecoder().decode([TimeEntry].self, from: d) {
            times = t
        } else {
            times = []
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(times) { UserDefaults.standard.set(d, forKey: "times\(n)") }
    }

    // MARK: Dotyk

    func down() {
        if phase == .running {
            stop()
            justStopped = true
            return
        }
        guard phase == .idle || phase == .inspect else { return }
        phase = phase == .idle ? .arming : .inspArming
        let w = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if self.phase == .arming { self.phase = .ready } else if self.phase == .inspArming { self.phase = .inspReady }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        hold = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: w)
    }

    func up() {
        hold?.cancel()
        if justStopped {
            justStopped = false
            return
        }
        switch phase {
        case .ready:
            if inspection {
                insp0 = Date()
                phase = .inspect
            } else {
                start(penalty: 0)
            }
        case .inspReady:
            let e = Date().timeIntervalSince(insp0)
            start(penalty: e > 17 ? -1 : (e > 15 ? 2000 : 0))
        case .arming: phase = .idle
        case .inspArming: phase = .inspect
        default: break
        }
    }

    private var pendingPenalty = 0

    private func start(penalty: Int) {
        pendingPenalty = penalty
        t0 = Date()
        phase = .running
    }

    private func stop() {
        let ms = Int(Date().timeIntervalSince(t0) * 1000)
        phase = .idle
        let e = TimeEntry(ms: ms, pen: pendingPenalty, scr: scramble.joined(separator: " "))
        times.append(e)
        save()
        lastText = text(e)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        newScramble()
    }

    /// Tekst na dużym wyświetlaczu w danej chwili.
    func display(at now: Date) -> String {
        switch phase {
        case .running: return formatTime(now.timeIntervalSince(t0) * 1000)
        case .inspect, .inspArming, .inspReady:
            let e = now.timeIntervalSince(insp0)
            return e < 15 ? String(Int(ceil(15 - e))) : (e < 17 ? "+2" : "DNF")
        default: return lastText
        }
    }

    var overlayHint: String {
        phase == .running ? "Stuknij w dowolne miejsce, aby zatrzymać"
            : "Inspekcja – obejrzyj kostkę. Przytrzymaj ekran i puść, by zacząć układać."
    }

    // MARK: Wyniki

    func text(_ t: TimeEntry) -> String {
        t.pen < 0 ? "DNF" : formatTime(t.value) + (t.pen > 0 ? "+" : "")
    }

    func togglePenalty(_ id: UUID, _ pen: Int) {
        guard let i = times.firstIndex(where: { $0.id == id }) else { return }
        times[i].pen = times[i].pen == pen ? 0 : pen
        save()
    }

    func remove(_ id: UUID) {
        times.removeAll { $0.id == id }
        save()
    }

    func clear() {
        times = []
        save()
    }

    var best: String {
        let f = times.map(\.value).filter { $0 != .infinity }
        return f.min().map(formatTime) ?? "–"
    }

    var mean: String {
        let f = times.map(\.value).filter { $0 != .infinity }
        return f.isEmpty ? "–" : formatTime(f.reduce(0, +) / Double(f.count))
    }

    func average(of k: Int) -> String {
        guard times.count >= k else { return "–" }
        let v = times.suffix(k).map(\.value).sorted()
        let mid = v.dropFirst().dropLast()
        if mid.contains(.infinity) { return "DNF" }
        return formatTime(mid.reduce(0, +) / Double(mid.count))
    }
}

/// Obszar dotyku timera (przytrzymanie i puszczenie).
struct TimerTouch: ViewModifier {
    let model: TimerModel
    @State private var pressed = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressed {
                        pressed = true
                        model.down()
                    }
                }
                .onEnded { _ in
                    pressed = false
                    model.up()
                })
    }
}

/// Pełnoekranowy widok podczas inspekcji i pomiaru.
struct TimerOverlay: View {
    @ObservedObject var model: TimerModel

    var body: some View {
        if model.isActive {
            ZStack {
                Color(red: 0.043, green: 0.05, blue: 0.063).ignoresSafeArea()
                VStack(spacing: 16) {
                    TimelineView(.periodic(from: Date(), by: 0.03)) { ctx in
                        Text(model.display(at: ctx.date))
                            .font(.system(size: 96, weight: .heavy, design: .monospaced))
                            .minimumScaleFactor(0.4)
                            .lineLimit(1)
                            .foregroundColor(model.tint)
                    }
                    Text(model.overlayHint)
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .modifier(TimerTouch(model: model))
        }
    }
}

struct TimerPanel: View {
    @ObservedObject var model: TimerModel
    @State private var confirmClear = false
    @State private var shownScramble: TimeEntry?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                sectionLabel("KOSTKA")
                SegPicker(items: [(2, "2×2"), (3, "3×3"), (4, "4×4"), (5, "5×5")], selected: model.n) { model.setSize($0) }
                Card {
                    sectionLabel("POMIESZANIE (ŻÓŁTY U GÓRY, ZIELONY Z PRZODU)")
                    Text(model.scramble.joined(separator: " "))
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                    Button(action: { model.newScramble() }) {
                        Label("Nowe pomieszanie", systemImage: "dice.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.accent)
                }
                VStack(spacing: 8) {
                    Text(model.lastText)
                        .font(.system(size: 60, weight: .heavy, design: .monospaced))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundColor(model.tint)
                    Text(md("Przytrzymaj, aż czas zrobi się **zielony**, puść = START · stuknij = STOP"))
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .padding(.horizontal, 10)
                .background(Color.black.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .modifier(TimerTouch(model: model))
                Toggle("Inspekcja 15 s (jak na zawodach WCA: po 15 s +2, po 17 s DNF)", isOn: $model.inspection)
                    .font(.subheadline)
                    .tint(Theme.accent)
                Card {
                    HStack(spacing: 6) {
                        stat(model.best, "najlepszy")
                        stat(model.average(of: 5), "ao5")
                        stat(model.average(of: 12), "ao12")
                        stat(model.mean, "średnia")
                    }
                    if model.times.isEmpty {
                        Text("Brak czasów – ułóż pierwszą kostkę!").font(.caption).foregroundColor(Theme.muted)
                    }
                    ForEach(Array(model.times.enumerated().reversed().prefix(50)), id: \.element.id) { i, t in
                        HStack(spacing: 6) {
                            Text("\(i + 1).").font(.caption).foregroundColor(Theme.muted).frame(width: 30, alignment: .leading)
                            Text(model.text(t)).font(.system(.body, design: .monospaced).weight(.bold))
                            Spacer()
                            small("+2", on: t.pen == 2000) { model.togglePenalty(t.id, 2000) }
                            small("DNF", on: t.pen < 0) { model.togglePenalty(t.id, -1) }
                            small("🔀", on: false) { shownScramble = t }
                            small("✕", on: false) { model.remove(t.id) }
                        }
                        .padding(.vertical, 3)
                    }
                    Button(role: .destructive, action: { confirmClear = true }) {
                        Label("Wyczyść sesję", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(14)
        }
        .background(Theme.bg)
        .alert("Wyczyścić wszystkie czasy dla \(model.n)×\(model.n)?", isPresented: $confirmClear) {
            Button("Wyczyść", role: .destructive) { model.clear() }
            Button("Anuluj", role: .cancel) {}
        }
        .alert(item: $shownScramble) { t in
            Alert(title: Text("Pomieszanie (\(model.text(t)))"), message: Text(t.scr), dismissButton: .default(Text("OK")))
        }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.subheadline, design: .monospaced).weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(l).font(.caption2).foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func small(_ s: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(s)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
                .background(on ? Color.orange : Theme.card2)
                .foregroundColor(on ? .black : .white)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }
}
