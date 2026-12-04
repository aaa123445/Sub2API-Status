import XCTest
@testable import Sub2APIStatus

final class UsageClientTests: XCTestCase {
    func testSnapshotDefaultsWithoutOptionalFields() throws {
        let payload = Data("{\"balance\":12.5,\"remaining\":9.25}".utf8)
        let snapshot = try UsageClient.parse(data: payload)
        XCTAssertEqual(snapshot.balance, Decimal(string: "12.5"))
        XCTAssertEqual(snapshot.remaining, Decimal(string: "9.25"))
        XCTAssertNil(snapshot.cacheHitRate)
    }

    func testParsesQuotaAndNestedDashboardTotals() throws {
        let payload = Data("""
        {
          "mode": "quota_limited",
          "unit": "USD",
          "quota": {"limit": 10, "used": 4.25, "remaining": 5.75},
          "usage": {
            "today": {"requests": 2, "total_tokens": 100, "cache_read_tokens": 0},
            "total": {"requests": 7, "total_tokens": 1200, "cache_read_tokens": 300}
          }
        }
        """.utf8)
        let snapshot = try UsageClient.parse(data: payload)
        XCTAssertEqual(snapshot.used, Decimal(string: "4.25"))
        XCTAssertEqual(snapshot.remaining, Decimal(string: "5.75"))
        XCTAssertEqual(snapshot.today, UsageCounters(requests: 2, tokens: 100, cacheReadTokens: 0))
        XCTAssertEqual(snapshot.total, UsageCounters(requests: 7, tokens: 1200, cacheReadTokens: 300))
        XCTAssertEqual(snapshot.formattedAmount, "$5.75")
        XCTAssertEqual(snapshot.unit, "USD")
    }

    func testDoesNotUseUnscopedCountersOrPreferQuotaToWalletBalance() throws {
        let payload = Data("""
        {"unit": "USD", "balance": 12.5, "remaining": 7, "requests": 200,
         "usage": {"today": {"requests": 0}, "total_requests": 100}}
        """.utf8)
        let snapshot = try UsageClient.parse(data: payload)
        XCTAssertEqual(snapshot.formattedAmount, "$12.50")
        XCTAssertEqual(snapshot.today.requests, 0)
        XCTAssertNil(snapshot.total.requests)
    }

    func testRejectsUnrelatedJSON() {
        XCTAssertThrowsError(try UsageClient.parse(data: Data("{\"ok\":true}".utf8)))
    }

    func testNormalizesVersionedBaseURL() throws {
        let url = try XCTUnwrap(UsageClient.normalizedBaseURL("example.com/v1/"))
        XCTAssertEqual(url.absoluteString, "https://example.com/v1")
    }

    func testCacheHitRateUsesCacheReadOverInputAndCacheRead() {
        XCTAssertEqual(CacheHitRate.calculate(cacheReadTokens: 486, inputTokens: 189), 486.0 / 675.0)
        XCTAssertNil(CacheHitRate.calculate(cacheReadTokens: 0, inputTokens: 0))
        XCTAssertNil(CacheHitRate.calculate(cacheReadTokens: nil, inputTokens: 10))
        XCTAssertNil(CacheHitRate.calculate(cacheReadTokens: -1, inputTokens: 10))
    }

    func testTokenCountsAlwaysUseMillions() {
        XCTAssertEqual(TokenCountFormat.millions(374_330_000), "374.33M")
        XCTAssertEqual(TokenCountFormat.millions(1_100_000), "1.10M")
        XCTAssertEqual(TokenCountFormat.millions(0), "0.00M")
        XCTAssertEqual(TokenCountFormat.millions(nil), "--")
    }
}
