import Foundation

/// Which remote ledger Zenith syncs to is still undecided (not Notion).
/// The app never writes to the network. Swap this type when a backend exists.
protocol LedgerSyncAdapter: Sendable {
    var id: String { get }
    func pull() async throws -> [RemoteLedgerRow]
    func push(_ rows: [RemoteLedgerRow]) async throws
}

struct RemoteLedgerRow: Equatable, Sendable {
    var id: String
    var amount: Decimal?
    var date: String
    var category: String?
    var payee: String?
    var location: String?
    var account: String?
    var payment: String?
    var kind: String?
    var notes: String
    var trip: String?
}

/// Local-only. Push is a no-op so a future caller cannot accidentally write.
struct NoOpSyncAdapter: LedgerSyncAdapter {
    let id = "none"
    func pull() async throws -> [RemoteLedgerRow] { [] }
    func push(_ rows: [RemoteLedgerRow]) async throws {
        // Intentionally empty: v1 is local-first and does not write off-device.
        _ = rows
    }
}

enum SyncRegistry {
    static var current: any LedgerSyncAdapter = NoOpSyncAdapter()
}
