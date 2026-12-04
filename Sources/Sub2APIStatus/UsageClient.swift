import Foundation
import CoreFoundation

struct UsageCounters: Equatable {
    var requests: Int?
    var tokens: Int?
    var cacheReadTokens: Int?
}

struct UsageSnapshot: Equatable {
    var balance: Decimal?
    var remaining: Decimal?
    var used: Decimal?
    var dailyLimit: Decimal?
    var today = UsageCounters()
    var total = UsageCounters()
    var daily: [DailyUsage] = []
    var averageDurationMS: Double?
    var todayCost: Decimal?
    var totalCost: Decimal?
    var todayCacheCreationTokens: Int?
    var totalCacheCreationTokens: Int?
    var cacheHitRate: Double?
    var unit: String?
    var fetchedAt: Date?

    static let empty = UsageSnapshot()

    var formattedAmount: String? {
        guard let amount = balance ?? remaining else { return nil }
        let value = amount.formatted(
            .number.precision(.fractionLength(2)).locale(Locale(identifier: "en_US"))
        )
        guard let unit, !unit.isEmpty else { return value }
        return unit.uppercased() == "USD" || unit == "$" ? "$" + value : value + " " + unit
    }
}

enum CacheHitRate {
    static func calculate(cacheReadTokens: Int?, inputTokens: Int?) -> Double? {
        guard let cacheReadTokens, let inputTokens,
              cacheReadTokens >= 0, inputTokens >= 0 else { return nil }
        let total = cacheReadTokens + inputTokens
        guard total > 0 else { return nil }
        return Double(cacheReadTokens) / Double(total)
    }
}

enum TokenCountFormat {
    static func millions(_ value: Int?) -> String {
        guard let value else { return "--" }
        let millions = Double(value) / 1_000_000
        return millions.formatted(
            .number.precision(.fractionLength(2)).locale(Locale(identifier: "en_US"))
        ) + "M"
    }
}

struct DailyUsage: Equatable {
    var date: String
    var requests: Int?
    var tokens: Int?
    var inputTokens: Int?
    var outputTokens: Int?
    var cacheReadTokens: Int?
    var cacheWriteTokens: Int?
    var cost: Decimal?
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

    func fetch(baseURL: String, apiKey: String, days: Int = 7, timeZone: TimeZone = .current) async throws -> UsageSnapshot {
        guard let host = Self.normalizedBaseURL(baseURL), !apiKey.isEmpty else {
            throw UsageClientError.missingConfiguration
        }
        let url = host.appending(path: host.lastPathComponent == "v1" ? "usage" : "v1/usage")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "days", value: String(days)),
            URLQueryItem(name: "timezone", value: timeZone.identifier)
        ]
        request.url = components.url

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
        let payload = root["data"] as? [String: Any] ?? root
        let usage = payload["usage"] as? [String: Any] ?? [:]
        let quota = payload["quota"] as? [String: Any] ?? payload
        let subscription = payload["subscription"] as? [String: Any] ?? [:]
        let unit = nestedValue(payload, keys: ["unit"]) as? String
            ?? (subscription["unit"] as? String)
            ?? (quota["unit"] as? String)
        let today = usage["today"] as? [String: Any] ?? [:]
        let total = usage["total"] as? [String: Any] ?? [:]
        let snapshot = UsageSnapshot(
            balance: decimalValue(payload, keys: ["balance"]),
            remaining: decimalValue(payload, keys: ["remaining"]) ?? decimalValue(quota, keys: ["remaining"]),
            used: decimalValue(payload, keys: ["used", "quota_used"]) ?? decimalValue(quota, keys: ["used"]),
            dailyLimit: decimalValue(payload, keys: ["daily_limit_usd", "daily_limit"])
                ?? decimalValue(subscription, keys: ["daily_limit_usd"])
                ?? decimalValue(quota, keys: ["limit"]),
            today: counters(usage["today"]),
            total: counters(usage["total"]),
            daily: dailyUsage(payload["daily_usage"]),
            averageDurationMS: doubleValue(usage, keys: ["average_duration_ms"]),
            todayCost: decimalValue(today, keys: ["actual_cost", "cost"]),
            totalCost: decimalValue(total, keys: ["actual_cost", "cost"]),
            todayCacheCreationTokens: intValue(today, keys: ["cache_creation_tokens"]),
            totalCacheCreationTokens: intValue(total, keys: ["cache_creation_tokens"]),
            cacheHitRate: doubleValue(payload, keys: ["cache_hit_rate"]),
            unit: unit,
            fetchedAt: fetchedAt
        )
        guard payload["mode"] as? String != nil || snapshot.balance != nil ||
              snapshot.remaining != nil || snapshot.used != nil || snapshot.dailyLimit != nil ||
              snapshot.cacheHitRate != nil ||
              payload["usage"] is [String: Any] else {
            throw UsageClientError.invalidServerResponse
        }
        return snapshot
    }

    private static func counters(_ value: Any?) -> UsageCounters {
        guard let fields = value as? [String: Any] else { return UsageCounters() }
        return UsageCounters(
            requests: intValue(fields, keys: ["requests"]),
            tokens: intValue(fields, keys: ["total_tokens"]),
            cacheReadTokens: intValue(fields, keys: ["cache_read_tokens"])
        )
    }

    private static func dailyUsage(_ value: Any?) -> [DailyUsage] {
        guard let values = value as? [[String: Any]] else { return [] }
        return values.compactMap { row in
            guard let date = row["date"] as? String else { return nil }
            return DailyUsage(
                date: date,
                requests: intValue(row, keys: ["requests"]),
                tokens: intValue(row, keys: ["total_tokens"]),
                inputTokens: intValue(row, keys: ["input_tokens"]),
                outputTokens: intValue(row, keys: ["output_tokens"]),
                cacheReadTokens: intValue(row, keys: ["cache_read_tokens"]),
                cacheWriteTokens: intValue(row, keys: ["cache_write_tokens", "cache_creation_tokens"]),
                cost: decimalValue(row, keys: ["actual_cost", "cost"])
            )
        }
    }

    static func normalizedBaseURL(_ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed.contains("://") ? trimmed : "https://\(trimmed)"),
              let scheme = components.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil else { return nil }
        while components.percentEncodedPath.hasSuffix("/") {
            components.percentEncodedPath.removeLast()
        }
        components.query = nil
        components.fragment = nil
        return components.url
    }

    private static func nestedValue(_ root: [String: Any], keys: [String]) -> Any? {
        for key in keys { if let value = root[key], !(value is NSNull) { return value } }
        return nil
    }

    private static func decimalValue(_ root: [String: Any], keys: [String]) -> Decimal? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return number.decimalValue }
        if let string = value as? String { return Decimal(string: string) }
        return nil
    }

    private static func intValue(_ root: [String: Any], keys: [String]) -> Int? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return Int(number.stringValue) }
        if let string = value as? String { return Int(string) }
        return nil
    }

    private static func doubleValue(_ root: [String: Any], keys: [String]) -> Double? {
        guard let value = nestedValue(root, keys: keys) else { return nil }
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }
}
