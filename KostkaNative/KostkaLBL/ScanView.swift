import SwiftUI
import AVFoundation
import simd

// MARK: - Aparat

/// Podgląd z aparatu i próbkowanie 9 pól siatki 3×3 ze środka kadru.
final class CameraController: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    /// Jaka część krótszego boku kadru zajmuje siatka (taka sama jak nakładka w widoku).
    static let gridFraction = 0.72
    var onSamples: (([SIMD3<Float>]) -> Void)?
    private let queue = DispatchQueue(label: "kostka.camera")
    private var configured = false
    private var lastTime: CFAbsoluteTime = 0
    private var device: AVCaptureDevice?

    func start(completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            self.queue.async {
                if !self.configured && !self.configure() {
                    DispatchQueue.main.async { completion(false) }
                    return
                }
                if !self.session.isRunning { self.session.startRunning() }
                DispatchQueue.main.async { completion(true) }
            }
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    /// Blokuje balans bieli po pierwszej ściance, żeby kolory kolejnych ścianek były porównywalne.
    func lockWhiteBalance(_ lock: Bool) {
        queue.async {
            guard let d = self.device, (try? d.lockForConfiguration()) != nil else { return }
            if lock, d.isWhiteBalanceModeSupported(.locked) {
                d.whiteBalanceMode = .locked
            } else if !lock, d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                d.whiteBalanceMode = .continuousAutoWhiteBalance
            }
            d.unlockForConfiguration()
        }
    }

    private func configure() -> Bool {
        guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: dev), session.canAddInput(input) else { return false }
        device = dev
        session.beginConfiguration()
        session.sessionPreset = .vga640x480
        session.addInput(input)
        let out = AVCaptureVideoDataOutput()
        out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        out.alwaysDiscardsLateVideoFrames = true
        out.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(out) else {
            session.commitConfiguration()
            return false
        }
        session.addOutput(out)
        if let c = out.connection(with: .video), c.isVideoOrientationSupported { c.videoOrientation = .portrait }
        session.commitConfiguration()
        configured = true
        return true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastTime < 0.1 { return }
        lastTime = now
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
        let p = base.assumingMemoryBound(to: UInt8.self)
        let side = Double(min(w, h)) * CameraController.gridFraction
        let x0 = (Double(w) - side) / 2, y0 = (Double(h) - side) / 2, cell = side / 3
        let half = Int(cell * 0.2)
        var out: [SIMD3<Float>] = []
        for r in 0..<3 {
            for c in 0..<3 {
                let cx = Int(x0 + (Double(c) + 0.5) * cell), cy = Int(y0 + (Double(r) + 0.5) * cell)
                // mediana z fragmentu pola – odporna na odblaski i krawędzie naklejek
                var rs: [UInt8] = [], gs: [UInt8] = [], bs: [UInt8] = []
                var y = max(0, cy - half)
                while y < min(h, cy + half) {
                    var x = max(0, cx - half)
                    while x < min(w, cx + half) {
                        let o = y * bpr + x * 4
                        bs.append(p[o]); gs.append(p[o + 1]); rs.append(p[o + 2])
                        x += 3
                    }
                    y += 3
                }
                if rs.isEmpty {
                    out.append(SIMD3(0, 0, 0))
                } else {
                    rs.sort(); gs.sort(); bs.sort()
                    let m = rs.count / 2
                    out.append(SIMD3(Float(rs[m]) / 255, Float(gs[m]) / 255, Float(bs[m]) / 255))
                }
            }
        }
        let samples = out
        DispatchQueue.main.async { self.onSamples?(samples) }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.backgroundColor = .black
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

// MARK: - Kolory

/// sRGB (0...1) → CIE Lab; jasność liczy się słabiej, bo zależy od oświetlenia ścianki.
private func lab(_ c: SIMD3<Float>) -> SIMD3<Float> {
    func lin(_ v: Float) -> Float { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    let r = lin(c.x), g = lin(c.y), b = lin(c.z)
    let x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    let z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    func f(_ t: Float) -> Float { t > 0.008856 ? pow(t, 1.0 / 3) : 7.787 * t + 16.0 / 116 }
    let fx = f(x), fy = f(y), fz = f(z)
    return SIMD3((116 * fy - 16) * 0.45, 500 * (fx - fy), 200 * (fy - fz))
}

// MARK: - Model skanera

/// Skanowanie kostki 3×3 aparatem: 6 ścianek po kolei, rozpoznanie kolorów, rozwiązanie.
final class ScanModel: ObservableObject {
    enum Phase { case scanning, review, result }

    /// Kolejność ścianek i standardowy kolor środka każdej z nich.
    static let faces: [Character] = ["F", "R", "B", "L", "U", "D"]
    static let colors: [Character] = ["G", "O", "B", "R", "Y", "W"]
    static let colorNames = ["zielony", "pomarańczowy", "niebieski", "czerwony", "żółty", "biały"]
    static let steps = [
        "Trzymaj kostkę tak: **żółty środek u góry, zielony do aparatu**. Ustaw przednią ściankę w ramce.",
        "Obróć całą kostkę w lewo – do aparatu trafia **prawa ścianka (pomarańczowy środek)**. Żółty nadal u góry.",
        "Jeszcze raz w lewo – teraz **tylna ścianka (niebieski środek)**.",
        "Jeszcze raz w lewo – **lewa ścianka (czerwony środek)**.",
        "Obróć w lewo, by zielony znów był z przodu. Potem **pochyl kostkę do siebie**: górna (żółta) ścianka do aparatu, zielona patrzy w dół.",
        "Wróć (żółty u góry, zielony z przodu) i **odchyl kostkę od siebie**: dolna (biała) ścianka do aparatu, zielona patrzy w górę.",
    ]

    @Published private(set) var phase: Phase = .scanning
    @Published private(set) var faceIndex = 0
    @Published private(set) var live: [SIMD3<Float>] = []
    @Published private(set) var labels: [[Int]] = (0..<6).map { Array(repeating: $0, count: 9) }
    @Published private(set) var cameraState = 0   // 0 = uruchamianie, 1 = działa, 2 = niedostępny
    @Published private(set) var error: String?
    /// Kolory właśnie zeskanowanej ścianki, czekające na potwierdzenie użytkownika.
    @Published private(set) var pending: [Int]?
    @Published var selected = 0
    @Published private(set) var method = "lbl"
    @Published private(set) var segs: [Segment] = []
    @Published private(set) var stages: [StageInfo] = []
    @Published private(set) var scramble: [String] = []

    let camera = CameraController()
    private let engine = Engine.shared
    private var samples: [[SIMD3<Float>]] = []
    private var shown = false
    /// Wywoływane, gdy użytkownik chce obejrzeć rozwiązanie krok po kroku w 3D.
    var onShow3D: (([String], String) -> Void)?

    init() {
        camera.onSamples = { [weak self] s in
            guard let self = self, self.shown, self.phase == .scanning else { return }
            self.live = s
        }
        if UserDefaults.standard.string(forKey: "method") == "cfop" { method = "cfop" }
    }

    var total: Int { segs.reduce(0) { $0 + $1.moves.count } }

    func activate() {
        shown = true
        if UserDefaults.standard.bool(forKey: "scanDemo") && phase == .scanning {
            demo()
            return
        }
        if phase == .scanning { startCamera() }
    }

    func deactivate() {
        shown = false
        camera.stop()
    }

    private func startCamera() {
        cameraState = 0
        camera.start { [weak self] ok in
            self?.cameraState = ok ? 1 : 2
        }
    }

    /// Typowe kolory naklejek (G, O, B, R, Y, W) – używane, zanim aparat zobaczy dany środek.
    private static let priors: [SIMD3<Float>] = [
        SIMD3(0.10, 0.60, 0.25), SIMD3(0.95, 0.45, 0.10), SIMD3(0.10, 0.30, 0.75),
        SIMD3(0.75, 0.12, 0.12), SIMD3(0.85, 0.80, 0.15), SIMD3(0.85, 0.85, 0.85),
    ]

    /// Kolory odniesienia: zeskanowane środki, a dla pozostałych – wartości typowe skorygowane o oświetlenie.
    private func references(with current: [SIMD3<Float>], face f: Int) -> [SIMD3<Float>] {
        var known: [Int: SIMD3<Float>] = [:]
        for (i, smp) in samples.enumerated() where i != f { known[i] = lab(smp[4]) }
        known[f] = lab(current[4])
        var shift = SIMD3<Float>(0, 0, 0)
        for (k, v) in known { shift += v - lab(ScanModel.priors[k]) }
        shift /= Float(max(1, known.count))
        return (0..<6).map { known[$0] ?? (lab(ScanModel.priors[$0]) + shift) }
    }

    private func classifyFace(_ smp: [SIMD3<Float>], face f: Int) -> [Int] {
        let refs = references(with: smp, face: f)
        return (0..<9).map { i in
            if i == 4 { return f }
            let v = lab(smp[i])
            return (0..<6).min { simd_distance(v, refs[$0]) < simd_distance(v, refs[$1]) } ?? f
        }
    }

    /// Zapisuje bieżącą ściankę z aparatu i prosi o potwierdzenie kolorów.
    func capture() {
        guard phase == .scanning, pending == nil, live.count == 9 else { return }
        let f = faceIndex
        if samples.count > f { samples.removeSubrange(f...) }
        samples.append(live)
        pending = classifyFace(live, face: f)
        if f == 0 { camera.lockWhiteBalance(true) }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Użytkownik potwierdził kolory ścianki.
    func confirm() {
        guard let p = pending else { return }
        labels[faceIndex] = p
        pending = nil
        if faceIndex == 5 {
            camera.stop()
            phase = .review
        } else {
            faceIndex += 1
        }
    }

    /// Powtórzenie skanu bieżącej ścianki.
    func retake() {
        guard pending != nil else { return }
        pending = nil
        if samples.count > faceIndex { samples.removeSubrange(faceIndex...) }
    }

    func paintPending(_ i: Int) {
        guard i != 4, pending != nil else { return }
        pending?[i] = selected
    }

    /// Powrót do poprzedniej ścianki (skan od nowa).
    func back() {
        guard phase == .scanning, faceIndex > 0 else { return }
        pending = nil
        faceIndex -= 1
        if samples.count > faceIndex { samples.removeSubrange(faceIndex...) }
    }

    func restart() {
        samples = []
        faceIndex = 0
        pending = nil
        camera.lockWhiteBalance(false)
        error = nil
        segs = []
        labels = (0..<6).map { Array(repeating: $0, count: 9) }
        phase = .scanning
        if shown { startCamera() }
    }

    /// Bez aparatu: użytkownik sam zaznacza kolory pól.
    func manual() {
        camera.stop()
        samples = []
        pending = nil
        error = nil
        labels = (0..<6).map { Array(repeating: $0, count: 9) }
        phase = .review
    }

    private func demo() {
        let s = Array(engine.scanFromScramble(engine.scramble(3)))
        guard s.count == 54 else { return }
        labels = (0..<6).map { f in (0..<9).map { i in ScanModel.faces.firstIndex(of: s[f * 9 + i]) ?? f } }
        phase = .review
    }

    func paint(_ f: Int, _ i: Int) {
        guard phase == .review, i != 4 else { return }
        labels[f][i] = selected
        error = nil
    }

    func count(_ k: Int) -> Int {
        labels.reduce(0) { $0 + $1.filter { $0 == k }.count }
    }

    func setMethod(_ m: String) {
        method = m
        if phase == .result { compute() }
    }

    func solve() {
        let str = String(labels.flatMap { $0.map { ScanModel.faces[max(0, $0)] } })
        guard let r = engine.scanSolve(str) else {
            error = "Błąd silnika."
            return
        }
        guard r.ok, let scr = r.scramble else {
            error = r.err ?? "Nie udało się rozwiązać."
            return
        }
        scramble = parseSeq(scr)
        error = nil
        compute()
        phase = .result
    }

    private func compute() {
        let r = engine.solveSync(n: 3, method: method, scramble: scramble)
        segs = r?.segs ?? []
        stages = r?.stages ?? []
    }

    func show3D() {
        onShow3D?(scramble, method)
    }

    func edit() {
        phase = .review
    }
}

// MARK: - Widoki

/// Górna część ekranu: podgląd aparatu z siatką albo rozłożona kostka.
struct ScanStage: View {
    @ObservedObject var model: ScanModel

    var body: some View {
        ZStack {
            Theme.bg
            if model.phase == .scanning, let p = model.pending {
                FaceGrid(labels: p) { model.paintPending($0) }
                    .padding(24)
            } else if model.phase == .scanning {
                cameraView
            } else {
                CubeNet(model: model).padding(12)
            }
        }
    }

    private var cameraView: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let grid = side * CGFloat(CameraController.gridFraction)
            ZStack {
                if model.cameraState == 1 {
                    CameraPreview(session: model.camera.session)
                        .frame(width: side, height: side)
                        .clipped()
                    // siatka 3×3 z kolorem odczytanym w każdym polu
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { r in
                            HStack(spacing: 0) {
                                ForEach(0..<3, id: \.self) { c in
                                    ZStack {
                                        Rectangle().stroke(Color.white.opacity(0.9), lineWidth: 2)
                                        if model.live.count == 9 {
                                            let v = model.live[r * 3 + c]
                                            Circle()
                                                .fill(Color(red: Double(v.x), green: Double(v.y), blue: Double(v.z)))
                                                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                                .frame(width: grid / 9, height: grid / 9)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .frame(width: grid, height: grid)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: model.cameraState == 0 ? "camera" : "camera.fill.badge.ellipsis")
                            .font(.largeTitle)
                            .foregroundColor(Theme.muted)
                        Text(model.cameraState == 0 ? "Uruchamiam aparat…"
                             : "Aparat jest niedostępny. Zezwól na dostęp w Ustawieniach → Kostka LBL albo wprowadź kolory ręcznie.")
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Jedna ścianka 3×3 w dużym powiększeniu (do potwierdzenia po skanie).
struct FaceGrid: View {
    let labels: [Int]
    let tap: (Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), cell = side / 3
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { c in
                            let i = r * 3 + c
                            RoundedRectangle(cornerRadius: cell * 0.16)
                                .fill(Color(uiColor: CubeRenderer.uiColor(ScanModel.colors[max(0, min(5, labels[i]))])))
                                .overlay(i == 4 ? Circle().fill(Color.black.opacity(0.35)).frame(width: cell * 0.22) : nil)
                                .padding(cell * 0.05)
                                .frame(width: cell, height: cell)
                                .onTapGesture { tap(i) }
                        }
                    }
                }
            }
            .frame(width: side, height: side)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Rozłożona kostka (siatka w kształcie krzyża); stuknięcie pola zmienia jego kolor.
struct CubeNet: View {
    @ObservedObject var model: ScanModel
    // pozycja (kolumna, wiersz) lewego górnego rogu każdej ścianki: F, R, B, L, U, D
    private let origin: [(Int, Int)] = [(3, 3), (6, 3), (9, 3), (0, 3), (3, 0), (3, 6)]

    var body: some View {
        GeometryReader { geo in
            let cell = min(geo.size.width / 12, geo.size.height / 9)
            let ox = (geo.size.width - cell * 12) / 2, oy = (geo.size.height - cell * 9) / 2
            ZStack(alignment: .topLeading) {
                ForEach(0..<6, id: \.self) { f in
                    ForEach(0..<9, id: \.self) { i in
                        let k = model.labels[f][i]
                        RoundedRectangle(cornerRadius: cell * 0.18)
                            .fill(k >= 0 ? Color(uiColor: CubeRenderer.uiColor(ScanModel.colors[k])) : Theme.card2)
                            .overlay(i == 4 ? Circle().fill(Color.black.opacity(0.35)).frame(width: cell * 0.25) : nil)
                            .frame(width: cell * 0.9, height: cell * 0.9)
                            .offset(x: ox + CGFloat(origin[f].0 + i % 3) * cell + cell * 0.05,
                                    y: oy + CGFloat(origin[f].1 + i / 3) * cell + cell * 0.05)
                            .onTapGesture { model.paint(f, i) }
                    }
                }
            }
        }
    }
}

struct ScanPanel: View {
    @ObservedObject var model: ScanModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                switch model.phase {
                case .scanning: scanning
                case .review: review
                case .result: result
                }
            }
            .padding(14)
        }
        .background(Theme.bg)
    }

    private var palette: some View {
        HStack(spacing: 6) {
            ForEach(0..<6, id: \.self) { k in
                Button(action: { model.selected = k }) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(uiColor: CubeRenderer.uiColor(ScanModel.colors[k])))
                        .frame(height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(model.selected == k ? Color.white : Color.clear, lineWidth: 3))
                }
                .accessibilityLabel(ScanModel.colorNames[k])
            }
        }
    }

    @ViewBuilder private var confirming: some View {
        Card {
            sectionLabel("ŚCIANKA \(model.faceIndex + 1) Z 6 – SPRAWDŹ")
            Text("Czy kolory są dobrze odczytane?").font(.title3.weight(.bold))
            Text("Porównaj obraz u góry ze ścianką kostki. Pojedyncze pole poprawisz, wybierając kolor poniżej i stukając w nie.")
                .font(.subheadline)
            palette
            HStack(spacing: 8) {
                Button(action: { model.retake() }) {
                    Label("Powtórz skan", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
                Button(action: { model.confirm() }) {
                    Label(model.faceIndex == 5 ? "Tak, koniec" : "Tak, dalej", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundColor(.black)
            }
        }
    }

    @ViewBuilder private var scanning: some View {
        if model.pending != nil {
            confirming
        } else {
            scanInstructions
        }
    }

    @ViewBuilder private var scanInstructions: some View {
        Card {
            sectionLabel("ŚCIANKA \(model.faceIndex + 1) Z 6")
            Text(md(ScanModel.steps[min(5, model.faceIndex)])).font(.subheadline)
            HStack(spacing: 6) {
                ForEach(0..<6, id: \.self) { i in
                    Capsule()
                        .fill(i < model.faceIndex ? Theme.green : (i == model.faceIndex ? Theme.accent : Theme.card2))
                        .frame(height: 6)
                }
            }
            Button(action: { model.capture() }) {
                Label("Zapisz ściankę", systemImage: "camera.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundColor(.black)
            .disabled(model.cameraState != 1 || model.live.count != 9)
            HStack {
                Button(action: { model.back() }) { Label("Poprzednia ścianka", systemImage: "arrow.uturn.backward") }
                    .disabled(model.faceIndex == 0)
                Button(action: { model.manual() }) { Label("Wprowadź ręcznie", systemImage: "hand.tap.fill") }
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
        }
        Card {
            Text("Wskazówki").font(.subheadline.weight(.bold))
            Text("• Cała ścianka ma wypełniać białą ramkę, każde pole w swojej kratce.\n• Dobre, równe światło; unikaj odblasków na naklejkach.\n• Kółka w kratkach pokazują kolor, który widzi aparat.\n• Po każdej ściance sprawdzasz odczyt i możesz powtórzyć skan albo poprawić pole.")
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
    }

    @ViewBuilder private var review: some View {
        Card {
            sectionLabel("SPRAWDŹ KOLORY")
            Text("Porównaj siatkę z kostką (środek: zielony z przodu, żółty u góry). Wybierz kolor i stuknij pole, aby je poprawić.")
                .font(.subheadline)
            HStack(spacing: 6) {
                ForEach(0..<6, id: \.self) { k in
                    Button(action: { model.selected = k }) {
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(uiColor: CubeRenderer.uiColor(ScanModel.colors[k])))
                                .frame(height: 34)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(model.selected == k ? Color.white : Color.clear, lineWidth: 3))
                            Text("\(model.count(k))")
                                .font(.caption.weight(.bold))
                                .foregroundColor(model.count(k) == 9 ? Theme.green : .orange)
                        }
                    }
                    .accessibilityLabel(ScanModel.colorNames[k])
                }
            }
            Text("Liczba pod kolorem to liczba pól – każdy kolor musi wystąpić 9 razy.")
                .font(.caption)
                .foregroundColor(Theme.muted)
            if let e = model.error {
                Text(e).font(.subheadline).foregroundColor(Color(red: 1, green: 0.42, blue: 0.42))
            }
            Button(action: { model.solve() }) {
                Label("Znajdź rozwiązanie", systemImage: "wand.and.stars")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundColor(.black)
            Button(action: { model.restart() }) { Label("Skanuj od nowa", systemImage: "arrow.counterclockwise") }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
        }
    }

    @ViewBuilder private var result: some View {
        Card {
            Text("✔ Kostka odczytana").font(.title3.weight(.bold))
            Text(md("Rozwiązanie: **\(model.total)** ruchów. Trzymaj kostkę tak jak przy skanowaniu: żółty środek u góry, zielony z przodu."))
                .font(.subheadline)
            SegPicker(items: [("lbl", "LBL (warstwami)"), ("cfop", "Fridrich (CFOP)")], selected: model.method) { model.setMethod($0) }
            Button(action: { model.show3D() }) {
                Label("Pokaż krok po kroku w 3D", systemImage: "cube.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundColor(.black)
            HStack {
                Button(action: { model.edit() }) { Label("Popraw kolory", systemImage: "pencil") }
                Button(action: { model.restart() }) { Label("Skanuj od nowa", systemImage: "camera.fill") }
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
        }
        Card {
            sectionLabel("LISTA RUCHÓW")
            ForEach(Array(model.segs.enumerated()), id: \.element.id) { i, s in
                if i == 0 || model.segs[i - 1].stage != s.stage {
                    Text("\(s.stage). \(model.stages.indices.contains(s.stage - 1) ? model.stages[s.stage - 1].title : "")")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.accent)
                        .padding(.top, 6)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.label).font(.caption).foregroundColor(.white)
                    Text(s.moves.joined(separator: " "))
                        .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                        .foregroundColor(Color(white: 0.85))
                        .textSelection(.enabled)
                }
            }
        }
    }
}
