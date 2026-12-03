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
}
