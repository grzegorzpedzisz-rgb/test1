import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AgentViewModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage("serverURL") private var serverURL: String = "http://192.168.1.10:8765"
    @AppStorage("token") private var token: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("http://192.168.1.10:8765", text: $serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Serwer agenta na Macu")
                } footer: {
                    Text("Adres i token wypisuje polecenie „python server.py” na Macu. iPhone i Mac muszą być w tej samej sieci Wi-Fi. Klucz OpenAI zostaje na Macu — nie wpisuj go tutaj.")
                }

                Section {
                    Button("Sprawdź połączenie") {
                        Task { await model.refresh() }
                    }
                    if model.isConnected {
                        Label("Połączono", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if let err = model.errorMessage {
                        Text(err).foregroundStyle(.red).font(.footnote)
                    }
                }

                Section("Zabezpieczenia (ustawiane w .env na Macu)") {
                    Text("• Przycisk STOP przerywa agenta natychmiast")
                    Text("• Limit kroków i akcji na zadanie")
                    Text("• Ekrany z polem hasła nie są wysyłane do AI")
                    Text("• Płatności, zakupy i usuwanie wymagają Twojej zgody")
                    Text("• Zablokowane aplikacje (np. bankowe)")
                }
                .font(.footnote)
            }
            .navigationTitle("Ustawienia")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Gotowe") { dismiss() } }
            }
        }
    }
}
