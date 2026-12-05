import SwiftUI

/// Przegląd algorytmów Fridricha (F2L, OLL, PLL) z odtwarzaniem na kostce.
final class AlgModel: ObservableObject {
    @Published private(set) var group = "oll"
    @Published private(set) var cur = 0
    @Published private(set) var pos = 0
    @Published private(set) var playing = false
    @Published private(set) var bigMove = ""
    @Published private(set) var bigDesc = ""

    let renderer: CubeRenderer
    private let engine = Engine.shared
    private var data: AlgSet?
    private var cube = NCube(3)
    private var shown = false
    private var animating = false
    private var token = 0

    init(renderer: CubeRenderer) {
        self.renderer = renderer
        if let g = UserDefaults.standard.string(forKey: "aGroup"), ["f2l", "oll", "pll"].contains(g) { group = g }
    }

    var items: [AlgCase] {
        guard let s = data else { return [] }
        return group == "f2l" ? s.f2l : (group == "pll" ? s.pll : s.oll)
    }

    var current: AlgCase? { items.indices.contains(cur) ? items[cur] : nil }
    var moves: [String] { current.map { parseSeq($0.alg) } ?? [] }

    var info: String {
        switch group {
        case "f2l": return "\(items.count) ułożeń pary F2L (slot z przodu po prawej). Algorytmy dobrane komputerowo jako najkrótsze."
        case "pll": return "21 przypadków PLL – permutacja ostatniej warstwy (widok z góry, paski = kolory boków)."
        default: return "57 przypadków OLL – orientacja ostatniej warstwy (żółte pola = żółte naklejki; paski = żółte na bokach)."
        }
    }

    func activate() {
        shown = true
        if data == nil {
            data = engine.algs()
            select(0)
        } else {
            renderer.sync(cube)
            updateBig()
        }
        renderer.setView(phi: group == "f2l" ? 1.25 : 0.95, animated: true)
    }

    func deactivate() {
        shown = false
        stopAll()
    }

    private func stopAll() {
        playing = false
        token += 1
        renderer.cancelAnimation()
        animating = false
    }

    func setGroup(_ g: String) {
        guard g != group else { return }
        group = g
        UserDefaults.standard.set(g, forKey: "aGroup")
        select(0)
        renderer.setView(phi: g == "f2l" ? 1.25 : 0.95, animated: true)
    }

    func select(_ i: Int) {
        stopAll()
        guard !items.isEmpty else { return }
        cur = (i + items.count) % items.count
        pos = 0
        var c = NCube(3)
        c.seq(parseSeq(items[cur].setup))
        cube = c
        if shown { renderer.sync(c) }
        updateBig()
    }

    func reset() { select(cur) }
    func prev() { select(cur - 1) }
    func next() { select(cur + 1) }

    func togglePlay() {
        if playing {
            playing = false
            return
        }
        if pos >= moves.count { select(cur) }
        playing = true
        step()
    }

    func stepOnce() {
        playing = false
        step()
    }

    private func step() {
        let mv = moves
        guard shown, !animating, pos < mv.count else {
            if pos >= mv.count { playing = false }
            return
        }
        let m = mv[pos]
        bigMove = m
        bigDesc = engine.describe(m)
        animating = true
        let t = token
        renderer.animate(m, on: cube, duration: 0.42) { [weak self] in
            guard let self = self, t == self.token else { return }
            self.cube.move(m)
            self.renderer.sync(self.cube)
            self.animating = false
            self.pos += 1
            self.updateBig()
            if self.pos >= mv.count { self.playing = false }
            if self.playing {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { [weak self] in
                    guard let self = self, t == self.token, self.playing else { return }
                    self.step()
                }
            }
        }
    }

    private func updateBig() {
        let mv = moves
        if pos < mv.count {
            bigMove = mv[pos]
            bigDesc = "następny: " + engine.describe(mv[pos])
        } else {
            bigMove = "✔"
            bigDesc = "ułożona"
        }
    }
}

struct AlgBig: View {
    @ObservedObject var model: AlgModel
    let mini: Bool

    var body: some View {
        BigMoveView(move: model.bigMove, desc: model.bigDesc, active: model.playing, mini: mini)
    }
}

struct AlgControls: View {
    @ObservedObject var model: AlgModel

    var body: some View {
        HStack(spacing: 10) {
            ctl("backward.end.alt.fill") { model.prev() }
            ctl("arrow.counterclockwise") { model.reset() }
            Button(action: { model.togglePlay() }) {
                Image(systemName: model.playing ? "pause.fill" : "play.fill")
                    .font(.title2.weight(.bold))
                    .frame(width: 64, height: 46)
                    .background(Theme.accent)
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            ctl("chevron.forward") { model.stepOnce() }
            ctl("forward.end.alt.fill") { model.next() }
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
    }
}

/// Rysunek przypadku: górna ściana 3×3 i paski boków.
struct AlgPic: View {
    let pic: String

    var body: some View {
        Canvas { ctx, _ in
            let ch = Array(pic)
            guard ch.count == 21 else { return }
            func fill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Character) {
                ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 2),
                         with: .color(Color(uiColor: CubeRenderer.uiColor(c))))
            }
            for j in 0..<3 {
                for i in 0..<3 {
                    fill(8 + CGFloat(i) * 16, 8 + CGFloat(j) * 16, 14, 14, ch[j * 3 + i])
                }
            }
            for i in 0..<3 {
                let o = 8 + CGFloat(i) * 16
                fill(o, 1, 14, 5, ch[9 + i])
                fill(o, 58, 14, 5, ch[12 + i])
                fill(1, o, 5, 14, ch[15 + i])
                fill(58, o, 5, 14, ch[18 + i])
            }
        }
        .frame(width: 64, height: 64)
    }
}

struct AlgsPanel: View {
    @ObservedObject var model: AlgModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                sectionLabel("ALGORYTMY FRIDRICHA (CFOP)")
                SegPicker(items: [("f2l", "F2L"), ("oll", "OLL"), ("pll", "PLL")], selected: model.group) { model.setGroup($0) }
                Card {
                    sectionLabel("WYBRANY")
                    Text(model.current?.name ?? "").font(.title3.weight(.bold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(Array(model.moves.enumerated()), id: \.offset) { i, m in
                                MoveChip(text: m, bg: i == model.pos ? Theme.accent : Theme.card2,
                                         fg: i == model.pos ? .black : (i < model.pos ? Theme.muted : .white))
                            }
                        }
                    }
                    Text("Kostka pokazuje przypadek. ▶ odtwarza algorytm, ⏮ ⏭ zmieniają przypadek.")
                        .font(.caption).foregroundColor(Theme.muted)
                }
                Text(model.info).font(.caption).foregroundColor(Theme.muted)
                ForEach(Array(model.items.enumerated()), id: \.element.id) { i, it in
                    Button(action: { model.select(i) }) {
                        HStack(spacing: 10) {
                            if !it.pic.isEmpty { AlgPic(pic: it.pic) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(it.name).font(.subheadline.weight(.bold)).foregroundColor(.white)
                                if !it.desc.isEmpty {
                                    Text(it.desc).font(.caption).foregroundColor(Theme.muted)
                                }
                                Text(it.alg)
                                    .font(.system(.footnote, design: .monospaced).weight(.semibold))
                                    .foregroundColor(Theme.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .background(i == model.cur ? Color(red: 0.165, green: 0.153, blue: 0.08) : Theme.card)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(i == model.cur ? Theme.accent : Color.clear, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(14)
        }
        .background(Theme.bg)
    }
}
