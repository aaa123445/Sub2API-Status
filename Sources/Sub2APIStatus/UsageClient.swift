import Foundation

struct UsageSnapshot: Equatable {
    var balance: Decimal?
    var remaining: Decimal?
    var used: Decimal?
    var dailyLimit: Decimal?
    var totalRequests: Int?
    var totalTokens: Int?
    var cacheReadTokens: Int?
    var cacheHitRate: Double?
    var fetchedAt: Date

    static let empty = UsageSnapshot(fetchedAt: .now)
}

enum UsageClientError: LocalizedError {
    case missingConfiguration
    case invalidServerResponse
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration:
            return "请先填写 Sub2API 地址和 API Key。"
        case .invalidServerResponse:
            return "服务器返回的数据格式无法识别。"
        case .httpStatus(let status):
            return status == 401 || status == 403
                ? "API Key 无效或没有查询权限。"
                : "查询失败（HTTP \(status)）。"
        }
    }
}

struct UsageClient {
    var session: URLSession = .shared

    func fetch(baseURL: String, apiKey: String) async throws -> UsageSnapshot {
        guard let host = normalizedBaseURL(baseURL), !apiKey.isEmpty else {
            throw UsageClientError.missingConfiguration
        }
        let url = host.appending(path: "v1/usage")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw UsageClientError.invalidServerResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw UsageClientError.httpStatus(response.statusCode)
        }
        return try Self.parse(data: data)
    }

    static func parse(data: Data, fetchedAt: Date = .now) throws -> UsageSnapshot {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw UsageClientError.invalidServerResponse
        }
        return UsageSnapshot(
            balance: decimalValue(root, keys: ["balance"]),
            remaining: decimalValue(root, keys: ["remaining"]),
            used: decimalValue(root, keys: ["used", "quota_used"]),
            dailyLimit: decimalValue(root, keys: ["daily_limit_usd", "daily_limit"]),
            totalRequests: intValue(root, keys: ["total_requests", "requests"]),
            totalTokens: intValue(root, keys: ["total_tokens"]),
            cacheReadTokens: intValue(root, keys: ["cache_read_tokens", "cached_tokens"]),
            cacheHitRate: doubleValue(root, keys: ["cache_hit_rate"]),
            fetchedAt: fetchedAt
        )
    }

    private func normalizedBaseURL(_ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed.contains("://") ? trimmed : "https://\(trimmed)"),
              let scheme = components.scheme?.lowercased(), ["https", "http"].contains(scheme),
              components.host != nil else { return nil }
        components.path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.query = nil
        components.fragment = nil
        return components.url
    }

    private static func nestedValue(_ root: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = root[key], !(value is NSNull) { return value }
            for container in ["data", "usage", "subscription"] {
                if let nested = root[container] as? [String: Any],
                   let value = nested[key], !(value is NSNull) { return value }
            }
        }
        return nil
    }

    private static func decimalValue(_ root: [String: Any], keys: [String]) -> Decimal? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber { return number.decimalValue }
        if let string = value as? String { return Decimal(string: string) }
        return nil
    }

    private static func intValue(_ root: [String: Any], keys: [String]) -> Int? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) }
        return nil
    }

    private static func doubleValue(_ root: [String: Any], keys: [String]) -> Double? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }
}
