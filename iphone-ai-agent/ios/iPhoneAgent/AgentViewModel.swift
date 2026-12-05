import Foundation
import SwiftUI

@MainActor
final class AgentViewModel: ObservableObject {
    @AppStorage("serverURL") var serverURL: String = "http://192.168.1.10:8765"
    @AppStorage("token") var token: String = ""

    @Published var command: String = ""
    @Published var status: AgentStatus?
    @Published var errorMessage: String?
    @Published var isConnected = false

    private var pollTask: Task<Void, Never>?

    var client: AgentClient { AgentClient(baseURL: serverURL, token: token) }

    var isBusy: Bool {
        guard let s = status?.status else { return false }
        return s == "running" || s == "waiting"
    }

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                let fast = self?.isBusy ?? false
                try? await Task.sleep(nanoseconds: fast ? 800_000_000 : 3_000_000_000)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refresh() async {
        do {
            status = try await client.status()
            isConnected = true
            errorMessage = nil
        } catch {
            isConnected = false
            errorMessage = error.localizedDescription
        }
    }

    func send() {
        let text = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        Task {
            do {
                try await client.sendTask(text)
                command = ""
                await refresh()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func stop() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        Task {
            do { try await client.stop() } catch { errorMessage = error.localizedDescription }
            await refresh()
        }
    }

    func resume() {
        Task {
            do { try await client.resume() } catch { errorMessage = error.localizedDescription }
            await refresh()
        }
    }

    func answer(_ approve: Bool) {
        Task {
            do { try await client.answer(approve) } catch { errorMessage = error.localizedDescription }
            await refresh()
        }
    }
}
