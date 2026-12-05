import SwiftUI

/// MVP 1: akcje, które aplikacja wykonuje SAMA, bez Maca (przez publiczne URL schemes iOS).
struct QuickActionsView: View {
    @Environment(\.openURL) private var openURL
    @State private var destination = ""
    @State private var phone = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Szybkie akcje (bez Maca)").font(.headline)

            HStack {
                TextField("Dokąd nawigować?", text: $destination)
                    .textFieldStyle(.roundedBorder)
                Button("Jedź") { navigate() }
                    .buttonStyle(.bordered)
                    .disabled(destination.isEmpty)
            }

            HStack {
                TextField("Numer telefonu", text: $phone)
                    .keyboardType(.phonePad)
                    .textFieldStyle(.roundedBorder)
                Button { open("tel:\(digits)") } label: { Image(systemName: "phone.fill") }
                    .buttonStyle(.bordered).disabled(digits.isEmpty)
                Button { open("sms:\(digits)") } label: { Image(systemName: "message.fill") }
                    .buttonStyle(.bordered).disabled(digits.isEmpty)
            }

            HStack {
                Button("Ustawienia") { open(UIApplication.openSettingsURLString) }
                Button("Safari") { open("https://www.google.com") }
                Button("Skróty") { open("shortcuts://") }
            }
            .buttonStyle(.bordered)
            .font(.footnote)
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var digits: String { phone.filter { "+0123456789".contains($0) } }

    private func navigate() {
        let q = destination.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let google = URL(string: "comgooglemaps://?daddr=\(q)&directionsmode=driving"),
           UIApplication.shared.canOpenURL(google) {
            openURL(google)
        } else {
            open("maps://?daddr=\(q)&dirflg=d")
        }
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { openURL(url) }
    }
}
