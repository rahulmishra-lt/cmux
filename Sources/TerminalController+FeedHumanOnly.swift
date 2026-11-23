import CMUXAgentLaunch
import Foundation

/// Human-only Feed decisions: a `feed.push` sent with `_human_only: true`
/// can be answered from the cmux UI but not through the socket reply verbs,
/// so the agent that asked (or a custom sidebar) cannot approve itself.
extension TerminalController {
    /// Runs a blocking `feed.push`, marking its request human-only when the
    /// params ask for it. A malformed ask is refused instead of silently
    /// becoming an ordinary, socket-answerable request.
    nonisolated func v2FeedPushAwaitingHuman(
        params: [String: Any],
        event: WorkstreamEvent,
        waitTimeout: TimeInterval,
        _ push: () -> V2CallResult
    ) -> V2CallResult {
        guard let flag = params["_human_only"] else { return push() }
        guard let isHumanOnly = flag as? Bool else {
            return .err(code: "invalid_params", message: "_human_only must be true or false", data: nil)
        }
        guard isHumanOnly else { return push() }
        guard let requestID = event.requestId, !requestID.isEmpty, waitTimeout > 0 else {
            return .err(
                code: "invalid_params",
                message: "_human_only needs a request id and wait_timeout_seconds above 0",
                data: nil
            )
        }
        return FeedCoordinator.humanOnlyRequests.whileAwaiting(requestID, push)
    }

    /// Runs a socket `feed.*.reply` body unless it targets a human-only
    /// request. UI and paired-phone replies do not come through here.
    ///
    /// The check here gives the caller its error. The one that decides is in
    /// `FeedWaiterRegistry.resolve`, under the registry lock: a reply racing
    /// the push past this check still cannot resolve the request.
    nonisolated func v2FeedSocketReply(
        params: [String: Any],
        _ reply: ([String: Any]) -> V2CallResult
    ) -> V2CallResult {
        if let requestID = params["request_id"] as? String,
           FeedCoordinator.humanOnlyRequests.contains(requestID)
            || FeedCoordinator.shared.isHumanOnlyRequest(requestID) {
            return .err(
                code: "human_only",
                message: "this request can only be answered from the cmux UI",
                data: ["request_id": requestID]
            )
        }
        return FeedWaiterRegistry.$replyIsFromSocket.withValue(true) { reply(params) }
    }
}
