import Foundation
import Combine

struct AvailabilitySample: Codable, Identifiable, Equatable {
    var id: Date { checkedAt }
    let checkedAt: Date
    let succeeded: Bool
}

@MainActor
final class AvailabilityMonitor: ObservableObject {
    @Published var enabled: Bool {
        didSet { UserDefaults.standard.set(enabled, forKey: Self.enabledKey) }
    }
    @Published var modelName: String {
        didSet { UserDefaults.standard.set(modelName, forKey: Self.modelKey) }
    }
    @Published var intervalMinutes: Int {
        didSet { UserDefaults.standard.set(intervalMinutes, forKey: Self.intervalKey) }
    }
    @Published var displayCount: Int {
        didSet { UserDefaults.standard.set(displayCount, forKey: Self.displayCountKey) }
    }
    @Published private(set) var samples: [AvailabilitySample]
    @Published private(set) var isChecking = false

    private static let enabledKey = "availabilityMonitorEnabled"
    private static let modelKey = "availabilityMonitorModel"
    private static let intervalKey = "availabilityMonitorIntervalMinutes"
    private static let displayCountKey = "availabilityMonitorDisplayCount"
    private static let samplesKey = "availabilityMonitorSamples"
    private var monitorTask: Task<Void, Never>?

    init() {
        enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        modelName = UserDefaults.standard.string(forKey: Self.modelKey) ?? ""
        intervalMinutes = min(max(UserDefaults.standard.object(forKey: Self.intervalKey) as? Int ?? 5, 1), 1440)
        displayCount = min(max(UserDefaults.standard.object(forKey: Self.displayCountKey) as? Int ?? 60, 60), 120)
        if let data = UserDefaults.standard.data(forKey: Self.samplesKey),
           let saved = try? JSONDecoder().decode([AvailabilitySample].self, from: data) {
            samples = Array(saved.suffix(120))
        } else {
            samples = []
        }
    }

    func start() {
        guard monitorTask == nil else { return }
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.enabled, !self.modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    await self.checkNow()
                }
                try? await Task.sleep(for: .seconds(self.intervalSeconds))
            }
        }
    }

    func configurationChanged(resetHistory: Bool = false) {
        if resetHistory {
            samples = []
            UserDefaults.standard.removeObject(forKey: Self.samplesKey)
        }
        monitorTask?.cancel()
        monitorTask = nil
        start()
    }

    func checkNow() async {
        guard !isChecking else { return }
        let model = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard enabled, !model.isEmpty,
              let baseURL = UserDefaults.standard.string(forKey: "serverURL"),
              let apiKey = KeychainStore.read(), !apiKey.isEmpty,
              let endpoint = UsageClient.normalizedBaseURL(baseURL) else { return }

        isChecking = true
        defer { isChecking = false }
        let succeeded = await probe(endpoint: endpoint, apiKey: apiKey, model: model)
        samples.append(AvailabilitySample(checkedAt: .now, succeeded: succeeded))
        samples = Array(samples.suffix(120))
        if let data = try? JSONEncoder().encode(samples) {
            UserDefaults.standard.set(data, forKey: Self.samplesKey)
        }
    }

    func sample(at slot: Int) -> AvailabilitySample? {
        let visibleSamples = samples.suffix(displayCount)
        let firstVisibleSlot = displayCount - visibleSamples.count
        guard slot >= firstVisibleSlot, slot < displayCount else { return nil }
        return visibleSamples[visibleSamples.index(visibleSamples.startIndex, offsetBy: slot - firstVisibleSlot)]
    }

    private var intervalSeconds: Int {
        min(max(intervalMinutes, 1), 1440) * 60
    }

    private func probe(endpoint: URL, apiKey: String, model: String) async -> Bool {
        let url = endpoint.appending(path: endpoint.lastPathComponent == "v1"
            ? "chat/completions"
            : "v1/chat/completions")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": model,
            "messages": [["role": "user", "content": "ping"]],
            "max_tokens": 1,
            "stream": false
        ])

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(response.statusCode)
        } catch {
            return false
        }
    }
}
