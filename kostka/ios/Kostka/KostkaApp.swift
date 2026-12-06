import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// Aplikacja to cienka natywna „rama” wokół strony z folderu `www` (index.html + three.js),
/// skopiowanej do paczki aplikacji podczas budowania. Działa w pełni offline.
@main
struct KostkaApp: App {
    var body: some Scene {
        WindowGroup {
            WebView()
                .ignoresSafeArea()
                .background(Color(red: 15 / 255, green: 17 / 255, blue: 21 / 255))
                .preferredColorScheme(.dark)
        }
    }
}

/// Serwuje pliki z `www` pod adresem app://kostka/… — stały adres sprawia,
/// że localStorage (czasy z timera, ustawienia) zostaje zapisany między uruchomieniami.
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "app"
    private let root = Bundle.main.resourceURL!.appendingPathComponent("www", isDirectory: true)

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let file = root.appendingPathComponent(String(path.dropFirst())).standardizedFileURL
        guard file.path.hasPrefix(root.standardizedFileURL.path),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": mime, "Content-Length": "\(data.count)"])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

struct WebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true

        let web = WKWebView(frame: .zero, configuration: config)
        let bg = UIColor(red: 15 / 255, green: 17 / 255, blue: 21 / 255, alpha: 1)
        web.isOpaque = false
        web.backgroundColor = bg
        web.scrollView.backgroundColor = bg
        web.scrollView.contentInsetAdjustmentBehavior = .never   // strona sama obsługuje safe-area
        web.scrollView.bounces = false
        web.allowsLinkPreview = false
        web.load(URLRequest(url: URL(string: "\(BundleSchemeHandler.scheme)://kostka/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
