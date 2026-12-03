import Foundation
import Combine

@MainActor
final class UsageModel: ObservableObject {
    @Published var snapshot = UsageSnapshot.empty
    @Published var baseURL = UserDefaults.standard.string(forKey: "serverURL") ?? ""
    @Published var errorMessage: String?
    @Published var isLoading = false

    var onStatusTitleChange: ((String) -> Void)?
    private let client = UsageClient()
    private var refreshTask: Task<Void, Never>?
    private let refreshInterval: Duration = .seconds(180)

    func start() {
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: self?.refreshInterval ?? .seconds(180))
            }
        }
    }

    func refresh() async {
        guard let key = KeychainStore.read(), !baseURL.isEmpty else {
            errorMessage = "请在设置中填写 Sub2API 地址和 API Key。"
            onStatusTitleChange?("S2API")
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            snapshot = try await client.fetch(baseURL: baseURL, apiKey: key)
            errorMessage = nil
            if let amount = snapshot.remaining ?? snapshot.balance {
                onStatusTitleChange?("¥\(NSDecimalNumber(decimal: amount).stringValue)")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveSettings(apiKey: String) throws {
        let normalizedURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedURL.isEmpty else { throw UsageClientError.missingConfiguration }
        try KeychainStore.save(apiKey)
        baseURL = normalizedURL
        UserDefaults.standard.set(normalizedURL, forKey: "serverURL")
        Task { await refresh() }
    }
}
