import XCTest
@testable import Zenith

final class ExpenseParserTests: XCTestCase {
    private let now = Dates.parseISO("2026-12-30")

    private func voice(_ text: String) -> ParsedExpense {
        ExpenseParser.parseVoiceExpense(text, now: now)
    }

    func testClassicUtterances() {
        let zomato = ExpenseParser.parseExpenseUtterance("Zomato pe 349", now: now)
        XCTAssertEqual(zomato.amount, 349)
        XCTAssertEqual(zomato.merchant, "Zomato")

        let chai = ExpenseParser.parseExpenseUtterance("spent 200 on chai", now: now)
        XCTAssertEqual(chai.amount, 200)
        XCTAssertTrue(chai.merchant.localizedCaseInsensitiveContains("chai"))

        let lunch = ExpenseParser.parseExpenseUtterance("Aaj lunch pe 150", now: now)
        XCTAssertEqual(lunch.amount, 150)
        XCTAssertTrue(lunch.merchant.localizedCaseInsensitiveContains("lunch"))
    }

    func testEmpty() {
        let empty = ExpenseParser.parseExpenseUtterance("", now: now)
        XCTAssertNil(empty.amount)
    }

    func testTwentyOneVoicePhrases() {
        struct Case {
            var text: String
            var amount: Double
            var categoryId: String?
            var payment: String?
            var accountId: String?
            var kind: String?
            var date: String?
        }

        let cases: [Case] = [
            Case(text: "₹500 diesel, cash", amount: 500, categoryId: "fuel", payment: "Cash", accountId: "cash", kind: "Everyday"),
            Case(text: "500 rs diesel cash", amount: 500, categoryId: "fuel", payment: "Cash", accountId: "cash"),
            Case(text: "paanch sau ka diesel cash mein", amount: 500, categoryId: "fuel", payment: "Cash", accountId: "cash"),
            Case(text: "1.5k uber upi", amount: 1500, categoryId: "cab", payment: "UPI", accountId: "bank"),
            Case(text: "spent 200 on chai", amount: 200, categoryId: "chai"),
            Case(text: "Zomato pe 349", amount: 349, categoryId: "tiffin"),
            Case(text: "Aaj lunch pe 150", amount: 150, categoryId: "dining", date: "2026-12-30"),
            Case(text: "पाँच सौ का डीजल कैश में", amount: 500, categoryId: "fuel", payment: "Cash", accountId: "cash"),
            Case(text: "do sau chai", amount: 200, categoryId: "chai"),
            Case(text: "teen sau zomato upi", amount: 300, categoryId: "tiffin", payment: "UPI"),
            Case(text: "paid 2500 rent card", amount: 2500, categoryId: "rent", payment: "Card", accountId: "card"),
            Case(text: "sawa sau petrol", amount: 125, categoryId: "fuel"),
            Case(text: "dedh hazaar shopping card se", amount: 1500, categoryId: "shopping", payment: "Card"),
            Case(text: "80 coffee", amount: 80, categoryId: "chai"),
            Case(text: "two hundred metro upi", amount: 200, categoryId: "metro", payment: "UPI"),
            Case(text: "2k diesel travel cash", amount: 2000, categoryId: "fuel", payment: "Cash", kind: "Travel"),
            Case(text: "पचास रुपये चाय", amount: 50, categoryId: "chai"),
            Case(text: "₹1,500 amazon card", amount: 1500, categoryId: "shopping", payment: "Card"),
            Case(text: "500 rupees diesel cash...", amount: 500, categoryId: "fuel", payment: "Cash"),
            Case(text: "500 का डीजल क्रैश में.", amount: 500, categoryId: "fuel", payment: "Cash"),
            Case(text: "पाँच साल का डीजल कैश मीन.", amount: 500, categoryId: "fuel", payment: "Cash")
        ]

        XCTAssertGreaterThanOrEqual(cases.count, 21, "need the 21 parser phrases")

        for c in cases {
            let got = voice(c.text)
            XCTAssertEqual(got.amount, c.amount, "\(c.text) amount: \(String(describing: got.amount))")
            if let categoryId = c.categoryId {
                XCTAssertEqual(got.categoryId, categoryId, "\(c.text) category: \(String(describing: got.categoryId))")
            }
            if let payment = c.payment {
                XCTAssertEqual(got.payment, payment, "\(c.text) payment: \(String(describing: got.payment))")
            }
            if let accountId = c.accountId {
                XCTAssertEqual(got.accountId, accountId, "\(c.text) account: \(String(describing: got.accountId))")
            }
            if let kind = c.kind {
                XCTAssertEqual(got.kind, kind, "\(c.text) kind: \(got.kind)")
            }
            XCTAssertEqual(got.date, c.date ?? "2026-12-30", "\(c.text) date")
        }
    }

    func testKalShiftsDate() {
        let kal = voice("kal 400 medicines cash")
        XCTAssertEqual(kal.amount, 400)
        XCTAssertEqual(kal.categoryId, "health")
        XCTAssertEqual(kal.date, "2026-12-29")
    }

    func testSplitWithThree() {
        let got = voice("₹600 dinner, split with 3")
        XCTAssertEqual(got.amount, 600)
        XCTAssertEqual(got.categoryId, "dining")
        XCTAssertEqual(got.splitPeople, 3)
    }

    func testDieselCashDraftShape() {
        let got = voice("₹500 diesel, cash")
        XCTAssertEqual(got.amount, 500)
        XCTAssertEqual(got.payment, "Cash")
        XCTAssertEqual(got.categoryId, "fuel")
        XCTAssertEqual(CategoryMap.ledger(forParserId: got.categoryId), .transport)
    }
}
