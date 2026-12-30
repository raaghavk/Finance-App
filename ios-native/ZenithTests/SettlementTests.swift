import XCTest
@testable import Zenith

final class SettlementTests: XCTestCase {
    func testEqualSplitThreeWays() {
        let people = Settlement.equalShares(total: 600, names: ["A", "B", "C"], payer: "A")
        XCTAssertEqual(people.first { $0.name == "A" }?.paid, 600)
        XCTAssertEqual(people.first { $0.name == "A" }?.share, 200)
        XCTAssertEqual(people.first { $0.name == "B" }?.share, 200)
        XCTAssertEqual(people.first { $0.name == "C" }?.paid, 0)

        let transfers = Settlement.minimize(people)
        XCTAssertEqual(transfers.count, 2)
        XCTAssertTrue(transfers.contains { $0.from == "B" && $0.to == "A" && $0.amount == 200 })
        XCTAssertTrue(transfers.contains { $0.from == "C" && $0.to == "A" && $0.amount == 200 })
    }

    func testUnequalShares() {
        let people = [
            SplitPerson(name: "A", paid: 600, share: 300),
            SplitPerson(name: "B", paid: 0, share: 200),
            SplitPerson(name: "C", paid: 0, share: 100)
        ]
        let transfers = Settlement.minimize(people)
        XCTAssertEqual(transfers.count, 2)
        XCTAssertTrue(transfers.contains { $0.from == "B" && $0.to == "A" && $0.amount == 200 })
        XCTAssertTrue(transfers.contains { $0.from == "C" && $0.to == "A" && $0.amount == 100 })
    }

    func testAlreadySquare() {
        let people = [
            SplitPerson(name: "A", paid: 100, share: 100),
            SplitPerson(name: "B", paid: 100, share: 100)
        ]
        XCTAssertTrue(Settlement.minimize(people).isEmpty)
    }

    func testRemainderGoesToPayer() {
        let people = Settlement.equalShares(total: 100, names: ["A", "B", "C"], payer: "A")
        let shares = people.map(\.share).reduce(0, +)
        XCTAssertEqual(shares, 100)
    }
}
