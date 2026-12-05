import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AgentViewModel
    @StateObject private var speech = SpeechRecognizer()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    connectionBanner
                    commandBox
                    if let q = model.status?.question { questionCard(q) }
                    statusCard
                    QuickActionsView()
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) { stopBar }
            .navigationTitle("AI Agent")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
        .onAppear { model.startPolling() }
        .onChange(of: scenePhase) { _, phase in
            phase == .active ? model.startPolling() : model.stopPolling()
        }
        .onChange(of: speech.transcript) { _, text in
            if !text.isEmpty { model.command = text }
        }
        .onChange(of: speech.isRecording) { wasRecording, isRecording in
            // Po zakończeniu dyktowania wyślij polecenie automatycznie
            if wasRecording && !isRecording && !model.command.isEmpty && !model.isBusy {
                model.send()
            }
        }
    }

    // MARK: - Sekcje

    private var connectionBanner: some View {
        HStack {
            Circle()
                .fill(model.isConnected ? .green : .red)
                .frame(width: 10, height: 10)
            Text(model.isConnected ? "Połączono z Makiem" : (model.errorMessage ?? "Brak połączenia"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private var commandBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Co mam zrobić na iPhonie?").font(.headline)
            TextField("np. Otwórz Mapy i wyznacz trasę do najbliższej apteki", text: $model.command, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button {
                    speech.toggle()
                } label: {
                    Label(speech.isRecording ? "Słucham…" : "Mów",
                          systemImage: speech.isRecording ? "waveform" : "mic.fill")
                }
                .buttonStyle(.bordered)
                .tint(speech.isRecording ? .red : .accentColor)

                Spacer()

                Button {
                    model.send()
                } label: {
                    Label("Wykonaj", systemImage: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.command.isEmpty || model.isBusy || !model.isConnected)
            }
            if let err = speech.error {
                Text(err).font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private func questionCard(_ q: AgentStatus.Question) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(q.kind == "manual" ? "Twoja kolej" : "Potrzebne potwierdzenie",
                  systemImage: "hand.raised.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(q.message)
            HStack {
                if q.kind == "manual" {
                    Button("Kontynuuj") { model.answer(true) }.buttonStyle(.borderedProminent)
                    Button("Przerwij", role: .destructive) { model.answer(false) }.buttonStyle(.bordered)
                } else {
                    Button("Pozwól") { model.answer(true) }.buttonStyle(.borderedProminent)
                    Button("Nie", role: .destructive) { model.answer(false) }.buttonStyle(.bordered)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let s = model.status {
                HStack {
                    Text(label(for: s.status)).font(.headline)
                    Spacer()
                    Text("krok \(s.step) · akcje \(s.actions)").font(.caption).foregroundStyle(.secondary)
                }
                if !s.task.isEmpty { Text(s.task).font(.subheadline).foregroundStyle(.secondary) }
                if !s.result.isEmpty { Text(s.result).padding(.vertical, 4) }
                if s.stopped {
                    Button("Wznów agenta") { model.resume() }.buttonStyle(.bordered)
                }
                Divider()
                ForEach(s.log.reversed()) { entry in
                    Text(entry.text)
                        .font(.caption.monospaced())
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("Uruchom serwer na Macu i wpisz jego adres oraz token w Ustawieniach.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var stopBar: some View {
        Button(role: .destructive) {
            model.stop()
        } label: {
            Label("STOP", systemImage: "stop.fill")
                .font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 56)
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .padding(.horizontal)
        .padding(.bottom, 4)
        .background(.bar)
    }

    private func label(for status: String) -> String {
        switch status {
        case "idle": return "Gotowy"
        case "running": return "Pracuję…"
        case "waiting": return "Czekam na Ciebie"
        case "done": return "Zrobione"
        case "stopped": return "Zatrzymany"
        case "error": return "Błąd"
        default: return status
        }
    }
}
