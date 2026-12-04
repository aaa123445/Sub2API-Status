import Foundation
import Combine

enum UsagePeriod: String, CaseIterable, Identifiable {
    case today = "今日"
    case lastSevenDays = "7 天"
    case lastThirtyDays = "30 天"

    var id: String { rawValue }

    var daysToFetch: Int {
        switch self {
        case .today: 1
        case .lastSevenDays: 7
        case .lastThirtyDays: 30
        }
    }
}

@MainActor
final class UsageModel: ObservableObject {
    @Published var snapshot = UsageSnapshot.empty
    @Published private(set) var baseURL = UserDefaults.standard.string(forKey: "serverURL") ?? ""
    @Published var errorMessage: String?
    @Published var isLoading = false
    @Published var selectedPeriod: UsagePeriod = .today

    var onStatusTitleChange: ((String) -> Void)?
    private let client = UsageClient()
    private var requestID = UUID()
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
        guard !isLoading else { return }
        let id = UUID()
        requestID = id
        guard let key = KeychainStore.read(), !baseURL.isEmpty else {
            errorMessage = "请在设置中填写 Sub2API 地址和 API Key。"
            onStatusTitleChange?("S2API")
            return
        }
        isLoading = true
        defer { if requestID == id { isLoading = false } }
        do {
            let result = try await client.fetch(
                baseURL: baseURL,
                apiKey: key,
                days: selectedPeriod.daysToFetch
            )
            guard requestID == id else { return }
            snapshot = result
            errorMessage = nil
            onStatusTitleChange?(result.formattedAmount ?? "S2API")
        } catch {
            guard requestID == id else { return }
            errorMessage = error.localizedDescription
        }
    }

    func selectPeriod(_ period: UsagePeriod) {
        guard selectedPeriod != period else { return }
        selectedPeriod = period
        snapshot.daily = []
        Task { await refresh() }
    }

    func saveSettings(serverURL: String, apiKey: String) throws {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = UsageClient.normalizedBaseURL(serverURL), !key.isEmpty else {
            throw UsageClientError.missingConfiguration
        }
        let normalizedURL = url.absoluteString
        try KeychainStore.save(key)
        requestID = UUID()
        isLoading = false
        snapshot = .empty
        errorMessage = nil
        onStatusTitleChange?("S2API")
        baseURL = normalizedURL
        UserDefaults.standard.set(normalizedURL, forKey: "serverURL")
        Task { await refresh() }
    }
}
