import Foundation

/// Port of `lib/parse-expense.js`. English / Hindi / Hinglish voice utterances
/// become a draft expense. Split hints (`split with 3`) are an addition for v1.
struct ParsedExpense: Equatable, Identifiable {
    var id: String { "\(transcript)|\(amount ?? -1)|\(date)|\(splitPeople ?? 0)" }
    var amount: Double?
    var merchant: String
    var payee: String
    var transcript: String
    var categoryId: String?
    var accountId: String?
    var payment: String?
    var kind: String
    var date: String
    var location: String
    var notes: String
    var splitPeople: Int?
    var splitNames: [String]
}

enum ExpenseParser {
    private static let devanagariDigits: [Character: Character] = [
        "०": "0", "१": "1", "२": "2", "३": "3", "४": "4",
        "५": "5", "६": "6", "७": "7", "८": "8", "९": "9"
    ]

    private static let num: [String: Double] = [
        "zero": 0, "ek": 1, "one": 1, "do": 2, "two": 2, "teen": 3, "three": 3,
        "char": 4, "chaar": 4, "four": 4, "paanch": 5, "panch": 5, "five": 5,
        "chhe": 6, "che": 6, "chhah": 6, "six": 6, "saat": 7, "sat": 7, "seven": 7,
        "aath": 8, "ath": 8, "eight": 8, "nau": 9, "nine": 9, "das": 10, "dus": 10, "ten": 10,
        "gyarah": 11, "gyaarah": 11, "eleven": 11, "barah": 12, "baarah": 12, "twelve": 12,
        "terah": 13, "thirteen": 13, "chaudah": 14, "chaudha": 14, "fourteen": 14,
        "pandrah": 15, "fifteen": 15, "solah": 16, "sixteen": 16,
        "satrah": 17, "seventeen": 17, "atharah": 18, "athra": 18, "eighteen": 18,
        "unnis": 19, "nineteen": 19, "bees": 20, "twenty": 20, "tees": 30, "thirty": 30,
        "chalis": 40, "chaalis": 40, "forty": 40, "pachaas": 50, "pachas": 50, "fifty": 50,
        "saath": 60, "sixty": 60, "sattar": 70, "seventy": 70, "assi": 80, "eighty": 80,
        "nabbe": 90, "ninety": 90,
        "एक": 1, "दो": 2, "तीन": 3, "चार": 4, "पाँच": 5, "पांच": 5, "छह": 6, "छे": 6,
        "सात": 7, "आठ": 8, "नौ": 9, "दस": 10, "बीस": 20, "तीस": 30, "चालीस": 40,
        "पचास": 50, "साठ": 60, "सत्तर": 70, "अस्सी": 80, "नब्बे": 90
    ]

    private static let scale: [String: Double] = [
        "sau": 100, "so": 100, "hundred": 100, "hazaar": 1000, "hazar": 1000,
        "thousand": 1000, "lakh": 100000, "lac": 100000,
        "saal": 100, "sal": 100,
        "सौ": 100, "साल": 100, "हजार": 1000, "हज़ार": 1000, "लाख": 100000
    ]

    private static let fraction: [String: Double] = [
        "sawa": 1.25, "savaa": 1.25, "sawaa": 1.25, "savva": 1.25,
        "dedh": 1.5, "dearh": 1.5, "deidh": 1.5,
        "dhai": 2.5, "adhai": 2.5, "paune": 0.75,
        "सवा": 1.25, "डेढ़": 1.5, "ढाई": 2.5, "पौने": 0.75
    ]

    private static let filler: Set<String> = [
        "ka", "ki", "ke", "ko", "mein", "me", "mai", "pe", "par",
        "on", "for", "of", "a", "an", "the", "and", "se", "with",
        "rupees", "rupee", "rupaye", "rupya", "rs", "inr", "only",
        "spent", "spend", "paid", "pay", "paying", "aaj", "today",
        "kal", "yesterday", "hai", "hain", "tha", "thi", "please", "mean",
        "का", "की", "के", "को", "में", "पे", "से", "मीन",
        "रुपये", "रुपए", "रुपया", "आज", "कल", "है",
        "split", "ways", "between", "among", "people", "persons", "friends"
    ]

    private struct PaymentHit {
        let needles: [String]
        let payment: String
        let accountId: String
    }

    private static let payments: [PaymentHit] = [
        PaymentHit(needles: ["credit card", "debit card", "card", "visa", "mastercard", "कार्ड"], payment: "Card", accountId: "card"),
        PaymentHit(needles: ["google pay", "phone pe", "phonepe", "gpay", "paytm", "bhim", "upi", "yupi", "यूपीआई"], payment: "UPI", accountId: "bank"),
        PaymentHit(needles: ["cash", "nakad", "nagd", "नकद", "कैश", "क्रैश", "crash"], payment: "Cash", accountId: "cash")
    ]

    private struct CategoryHit {
        let id: String
        let keys: [String]
    }

    private static let categories: [CategoryHit] = [
        CategoryHit(id: "fuel", keys: ["diesel", "petrol", "fuel", "fastag", "gas station", "petrol pump", "डीजल", "पेट्रोल", "फ्यूल"]),
        CategoryHit(id: "chai", keys: ["chai", "coffee", "tea", "cafe", "cappuccino", "latte", "चाय", "कॉफी", "कॉफ़ी"]),
        CategoryHit(id: "tiffin", keys: ["zomato", "swiggy", "tiffin", "lunchbox", "ज़ोमैटो", "स्वाइगी"]),
        CategoryHit(id: "dining", keys: ["lunch", "dinner", "breakfast", "restaurant", "dining", "pizza", "burger", "dosa", "meal", "लंच", "डिनर"]),
        CategoryHit(id: "kirana", keys: ["kirana", "grocery", "groceries", "sabzi", "vegetables", "किराना", "सब्जी"]),
        CategoryHit(id: "auto", keys: ["auto", "rickshaw", "rapido", "ऑटो", "रिक्शा"]),
        CategoryHit(id: "cab", keys: ["uber", "ola", "cab", "taxi", "कैब", "टैक्सी"]),
        CategoryHit(id: "metro", keys: ["metro", "bus", "train", "local", "मेट्रो", "बस"]),
        CategoryHit(id: "rent", keys: ["rent", "kiraya", "किराया"]),
        CategoryHit(id: "health", keys: ["medicine", "medicines", "medical", "pharmacy", "doctor", "hospital", "clinic", "दवा", "दवाई"]),
        CategoryHit(id: "shopping", keys: ["shopping", "amazon", "flipkart", "myntra", "clothes", "शॉपिंग"]),
        CategoryHit(id: "entertainment", keys: ["movie", "pvr", "netflix", "cinema", "फिल्म"]),
        CategoryHit(id: "broadband", keys: ["wifi", "broadband", "internet", "jio fiber", "airtel fiber", "ब्रॉडबैंड"]),
        CategoryHit(id: "electricity", keys: ["electricity", "bijli", "power bill", "बिजली"]),
        CategoryHit(id: "lpg", keys: ["lpg", "cylinder", "gas bill", "एलपीजी"]),
        CategoryHit(id: "puja", keys: ["puja", "pooja", "temple", "पूजा"]),
        CategoryHit(id: "travel", keys: ["flight", "airline", "visa", "hotel", "hostel", "trip", "travel", "फ्लाइट", "होटल"])
    ]

    static func parseVoiceExpense(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> ParsedExpense {
        let raw = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        let today = isoDate(now, calendar: calendar)
        if raw.isEmpty {
            return ParsedExpense(
                amount: nil, merchant: "", payee: "", transcript: "",
                categoryId: nil, accountId: nil, payment: nil,
                kind: "Everyday", date: today, location: "", notes: "",
                splitPeople: nil, splitNames: []
            )
        }

        let payment = detectPayment(raw)
        let category = detectCategory(raw)
        let kind = detectKind(raw)
        let date = detectDate(raw, today: today)
        let tokens = tokenize(raw)
        let spoken = parseSpokenAmount(tokens)
        var amount = spoken.amount
        if amount == nil { amount = parseNumericAmount(raw) }

        var used = spoken.used
        let split = detectSplit(raw, tokens: tokens, used: &used)

        var merchant = leftoverMerchant(tokens: tokens, used: used, raw: raw, category: category)
        if merchant.isEmpty {
            let cleaned = foldDigits(raw)
                .replacingOccurrences(of: "₹", with: " ")
                .replacingOccurrences(of: #"\b(\d[\d,]*(?:\.\d{1,2})?)\s*k?\b"#, with: " ", options: .regularExpression)
                .replacingOccurrences(
                    of: #"\b(aaj|kal|today|yesterday|spent|spend|paid|pay|on|for|pe|rupees?|rs|inr|ka|ki|ke|mein|me|cash|upi|card|नकद|कैश|यूपीआई|कार्ड|split|ways)\b"#,
                    with: " ",
                    options: [.regularExpression, .caseInsensitive]
                )
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            merchant = titleCase(cleaned)
        }

        var categoryId = category?.id
        if categoryId == nil, merchant.range(of: #"\b(chai|coffee|tea|चाय)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
            categoryId = "chai"
        }

        return ParsedExpense(
            amount: amount,
            merchant: merchant,
            payee: merchant,
            transcript: raw,
            categoryId: categoryId,
            accountId: payment.accountId,
            payment: payment.payment,
            kind: kind,
            date: date,
            location: "",
            notes: raw,
            splitPeople: split.count,
            splitNames: split.names
        )
    }

    static func parseExpenseUtterance(_ text: String, now: Date = Date()) -> ParsedExpense {
        parseVoiceExpense(text, now: now)
    }

    // MARK: - Split

    private struct SplitHint {
        var count: Int?
        var names: [String]
    }

    private static func detectSplit(_ text: String, tokens: [String], used: inout Set<Int>) -> SplitHint {
        let lower = text.lowercased()
        if let match = lower.range(of: #"split\s+(?:with|between|among)?\s*(\d+)\s*(?:ways|people|persons|friends)?"#, options: .regularExpression) {
            let slice = String(lower[match])
            let number = slice.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }.first.flatMap(Int.init)
            markSplitTokens(tokens, used: &used)
            return SplitHint(count: number, names: [])
        }
        if let match = lower.range(of: #"split\s+with\s+([a-z][a-z\s,]+)"#, options: .regularExpression) {
            let captured = String(lower[match])
                .replacingOccurrences(of: #"^split\s+with\s+"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\band\b"#, with: ",", options: .regularExpression)
            let names = captured.split(separator: ",").map { titleCase($0.trimmingCharacters(in: .whitespaces)) }.filter { !$0.isEmpty && $0.lowercased() != "me" }
            if !names.isEmpty {
                markSplitTokens(tokens, used: &used)
                for (i, tok) in tokens.enumerated() where names.contains(where: { $0.caseInsensitiveCompare(tok) == .orderedSame }) {
                    used.insert(i)
                }
                return SplitHint(count: names.count + 1, names: names)
            }
        }
        return SplitHint(count: nil, names: [])
    }

    private static func markSplitTokens(_ tokens: [String], used: inout Set<Int>) {
        let skip: Set<String> = ["split", "with", "between", "among", "ways", "people", "persons", "friends"]
        for (i, tok) in tokens.enumerated() {
            if skip.contains(normToken(tok)) { used.insert(i) }
        }
    }

    // MARK: - Amounts

    private static func parseSpokenAmount(_ tokens: [String]) -> (amount: Double?, used: Set<Int>) {
        var total: Double = 0
        var current: Double = 0
        var used = Set<Int>()
        var i = 0
        let n = tokens.count
        while i < n {
            let w = normToken(tokens[i])
            if let frac = fraction[w], i + 1 < n, let sc = scale[normToken(tokens[i + 1])] {
                current += frac * sc
                used.insert(i)
                used.insert(i + 1)
                i += 2
                continue
            }
            if let val = num[w] {
                if i + 1 < n, let sc = scale[normToken(tokens[i + 1])] {
                    if sc >= 1000 {
                        total += (current + val) * sc
                        current = 0
                    } else {
                        current += val * sc
                    }
                    used.insert(i)
                    used.insert(i + 1)
                    i += 2
                    continue
                }
                current += val
                used.insert(i)
                i += 1
                continue
            }
            if let sc2 = scale[w], w != "so" {
                if sc2 >= 1000 {
                    total += (current == 0 ? 1 : current) * sc2
                    current = 0
                } else {
                    if current == 0 { current = sc2 }
                    if current < sc2 { current = sc2 }
                }
                used.insert(i)
                i += 1
                continue
            }
            i += 1
        }
        let amount = total + current
        if amount <= 0 { return (nil, []) }
        return (amount, used)
    }

    static func parseNumericAmount(_ text: String) -> Double? {
        let s = foldDigits(text)
        if let k = firstMatch(s, #"(\d+(?:\.\d+)?)\s*k\b"#), let n = Double(k), n * 1000 > 0 {
            return n * 1000
        }
        if let western = firstMatch(s, #"(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?)"#) {
            let n = Double(western.replacingOccurrences(of: ",", with: "")) ?? 0
            if n > 0 { return n }
        }
        if let indian = firstMatch(s, #"(\d{1,3}(?:,\d{2}){2,}(?:\.\d{1,2})?)"#) {
            let n = Double(indian.replacingOccurrences(of: ",", with: "")) ?? 0
            if n > 0 { return n }
        }
        if let plain = firstMatch(s, #"(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2})?)"#) {
            let n = Double(plain) ?? 0
            if n > 0 && n < 100_000_000 { return n }
        }
        return nil
    }

    // MARK: - Detect

    private static func detectPayment(_ text: String) -> (payment: String?, accountId: String?) {
        for hit in payments {
            for needle in hit.needles where containsNeedle(text, needle) {
                return (hit.payment, hit.accountId)
            }
        }
        return (nil, nil)
    }

    private static func detectCategory(_ text: String) -> CategoryHit? {
        let lower = text.lowercased()
        for cat in categories {
            for key in cat.keys where lower.contains(key.lowercased()) {
                return cat
            }
        }
        return nil
    }

    private static func detectKind(_ text: String) -> String {
        if text.range(of: #"\b(travel|trip|flight|hotel|visa|holiday|यात्रा|ट्रिप|फ्लाइट|होटल)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return "Travel"
        }
        return "Everyday"
    }

    private static func detectDate(_ text: String, today: String) -> String {
        if text.range(of: #"\b(kal|yesterday|कल)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return shiftISO(today, days: -1)
        }
        return today
    }

    private static func leftoverMerchant(tokens: [String], used: Set<Int>, raw: String, category: CategoryHit?) -> String {
        var parts: [String] = []
        for (i, token) in tokens.enumerated() {
            if used.contains(i) { continue }
            let w = normToken(token)
            if w.isEmpty { continue }
            if filler.contains(w) || filler.contains(token) { continue }
            if w.range(of: #"^\d+(\.\d+)?k?$"#, options: .regularExpression) != nil { continue }
            if paymentHit(w) != nil || paymentHit(token) != nil { continue }
            parts.append(token)
        }
        var joined = parts.joined(separator: " ").replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        if let category {
            var stripped = joined
            for key in category.keys {
                if key.range(of: #"[ऀ-ॿ]"#, options: .regularExpression) != nil {
                    stripped = stripped.replacingOccurrences(of: key, with: " ")
                } else {
                    let escaped = NSRegularExpression.escapedPattern(for: key)
                    stripped = stripped.replacingOccurrences(of: "\\b\(escaped)\\b", with: " ", options: [.regularExpression, .caseInsensitive])
                }
            }
            stripped = stripped.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
            if stripped.isEmpty { return titleCase(matchedKey(raw, category.keys)) }
            joined = stripped
        }
        return titleCase(joined)
    }

    private static func paymentHit(_ token: String) -> PaymentHit? {
        let w = token
        for hit in payments {
            for needle in hit.needles {
                if containsNeedle(w, needle) || w == needle { return hit }
            }
        }
        return nil
    }

    private static func matchedKey(_ text: String, _ keys: [String]) -> String {
        let raw = text
        let lower = raw.lowercased()
        for k in keys {
            if k.range(of: #"[ऀ-ॿ]"#, options: .regularExpression) != nil {
                if raw.contains(k) { return k }
            } else if lower.contains(k.lowercased()) {
                return k
            }
        }
        return keys[0]
    }

    // MARK: - Helpers

    private static func containsNeedle(_ text: String, _ needle: String) -> Bool {
        if needle.isEmpty { return false }
        if needle.range(of: #"[ऀ-ॿ]"#, options: .regularExpression) != nil {
            return text.contains(needle)
        }
        let escaped = NSRegularExpression.escapedPattern(for: needle)
        return text.range(of: "\\b\(escaped)\\b", options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func foldDigits(_ s: String) -> String {
        String(s.map { devanagariDigits[$0] ?? $0 })
    }

    private static func tokenize(_ raw: String) -> [String] {
        let s = foldDigits(raw)
            .replacingOccurrences(of: "₹", with: " ")
            .replacingOccurrences(of: #"[.,;:!?]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"[|/\\]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? [] : s.split(separator: " ").map(String.init)
    }

    private static func normToken(_ w: String) -> String {
        w.lowercased().replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
    }

    private static func titleCase(_ s: String) -> String {
        let t = s.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: ",.-")))
        guard let first = t.first else { return "" }
        return String(first).uppercased() + t.dropFirst()
    }

    static func isoDate(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func shiftISO(_ iso: String, days: Int) -> String {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return iso }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.current
        guard let date = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let shifted = cal.date(byAdding: .day, value: days, to: date) else { return iso }
        return isoDate(shifted, calendar: cal)
    }

    private static func firstMatch(_ text: String, _ pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        let group = match.numberOfRanges > 1 ? 1 : 0
        guard let swiftRange = Range(match.range(at: group), in: text) else { return nil }
        return String(text[swiftRange])
    }
}
