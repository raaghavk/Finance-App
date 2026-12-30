import XCTest
@testable import Zenith

final class CurrencyTests: XCTestCase {
    func testTHBToINR() {
        XCTAssertEqual(CurrencyMath.toINR(amount: 100, rate: Decimal(string: "2.4")!), 240)
    }

    func testRoundTrip() {
        let inr = CurrencyMath.toINR(amount: 50, rate: 83)
        XCTAssertEqual(CurrencyMath.fromINR(amountINR: inr, rate: 83), 50)
    }

    func testZeroRate() {
        XCTAssertEqual(CurrencyMath.fromINR(amountINR: 100, rate: 0), 0)
    }

    func testPairKey() {
        XCTAssertEqual(CurrencyMath.pairKey(from: "thb", to: "inr"), "THB-INR")
    }

    func testStarterBook() {
        XCTAssertEqual(CurrencyBook.info("THB").starterINR, Decimal(string: "2.4"))
        XCTAssertEqual(CurrencyBook.info("INR").starterINR, 1)
    }
}
