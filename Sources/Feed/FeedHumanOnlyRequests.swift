import Foundation
import os

/// Request ids whose blocking `feed.push` is asking for a human answer right
/// now (`_human_only`). `FeedWaiterRegistry` copies the mark onto the request
/// when it registers, where it stays for the request's life; the socket reply
/// verbs refuse such a request, so only the cmux UI (Feed panel, notification
/// actions, a paired phone) can resolve it.
final class FeedHumanOnlyRequests: Sendable {
    /// Waiters per request id: retried hooks can share one id.
    private let waiterCounts = OSAllocatedUnfairLock(initialState: [String: Int]())

    func contains(_ requestID: String) -> Bool {
        waiterCounts.withLock { $0[requestID] != nil }
    }

    /// Records `requestID` while `wait` blocks on its decision and forgets it
    /// once the wait ends (resolved, timed out or failed). A `nil` id runs
    /// `wait` untracked.
    func whileAwaiting<Outcome>(_ requestID: String?, _ wait: () -> Outcome) -> Outcome {
        guard let requestID else { return wait() }
        waiterCounts.withLock { $0[requestID, default: 0] += 1 }
        defer {
            waiterCounts.withLock { counts in
                let remaining = (counts[requestID] ?? 1) - 1
                counts[requestID] = remaining > 0 ? remaining : nil
            }
        }
        return wait()
    }
}

extension FeedCoordinator {
    /// The human-only request ids currently waiting on this coordinator.
    static let humanOnlyRequests = FeedHumanOnlyRequests()

    /// Whether a live request was marked human-only by any hook that pushed it.
    func isHumanOnlyRequest(_ requestID: String) -> Bool { waiterRegistry.isHumanOnly(requestID) }
}
