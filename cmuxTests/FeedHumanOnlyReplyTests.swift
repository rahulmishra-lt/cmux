import CMUXAgentLaunch
import Foundation
import Testing

#if canImport(cmux_DEV)
@testable import cmux_DEV
#elseif canImport(cmux)
@testable import cmux
#endif

extension FeedCoordinatorTests {
    private static func requestLine(method: String, params: [String: Any]) throws -> String {
        let request: [String: Any] = ["id": method, "method": method, "params": params]
        return try #require(String(data: JSONSerialization.data(withJSONObject: request), encoding: .utf8))
    }

    private static func decoded(_ responseLine: String) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(responseLine.utf8)) as? [String: Any])
    }

    /// Sends a blocking permission `feed.push` over the socket path and returns
    /// once its card is in the store, with the task that holds the push response.
    private static func pushBlockingPermission(
        requestId: String,
        humanOnly: Bool
    ) async throws -> Task<String, Never> {
        let ingested = DispatchSemaphore(value: 0)
        await MainActor.run {
            FeedCoordinator.shared.install(store: WorkstreamStore(ringCapacity: 10))
            FeedCoordinatorTestHooks.afterBlockingEventIngested = { _, ingestedRequestId in
                if ingestedRequestId == requestId { ingested.signal() }
            }
        }
        let pushLine = try requestLine(method: "feed.push", params: [
            "wait_timeout_seconds": 5,
            "_human_only": humanOnly,
            "event": [
                "session_id": "session-\(requestId)",
                "hook_event_name": "PermissionRequest",
                "_source": "claude",
                "tool_name": "Deploy",
                "_opencode_request_id": requestId,
            ],
        ])
        let push = Task.detached { TerminalController.shared.handleSocketLine(pushLine) }
        let wasIngested = await Task.detached { ingested.wait(timeout: .now() + 2) == .success }.value
        try #require(wasIngested, "feed.push never reached the store")
        return push
    }

    private static func socketPermissionReply(requestId: String) async throws -> [String: Any] {
        let replyLine = try requestLine(
            method: "feed.permission.reply",
            params: ["request_id": requestId, "mode": "once"]
        )
        return try decoded(await Task.detached { TerminalController.shared.handleSocketLine(replyLine) }.value)
    }

    @Test func humanOnlyRequestRefusesSocketReplyAndResolvesFromTheUI() async throws {
        let requestId = "human-only-request"
        defer { Self.resetFeedCoordinatorTestHooks() }
        let push = try await Self.pushBlockingPermission(requestId: requestId, humanOnly: true)

        let socketReply = try await Self.socketPermissionReply(requestId: requestId)
        let error = try #require(socketReply["error"] as? [String: Any])
        #expect(error["code"] as? String == "human_only")
        #expect(FeedCoordinator.shared.isAwaitingDecision(requestId: requestId))

        // The Feed panel, notification actions and the paired phone call this directly.
        FeedCoordinator.shared.deliverReply(requestId: requestId, decision: .permission(.deny))

        let result = try #require(try Self.decoded(await push.value)["result"] as? [String: Any])
        #expect(result["status"] as? String == "resolved")
        #expect((result["decision"] as? [String: Any])?["mode"] as? String == "deny")
        #expect(!FeedCoordinator.humanOnlyRequests.contains(requestId))
    }

    /// A child agent can read a pending request's id and event from `feed.list`
    /// and push the same event without the flag, which joins the request. The
    /// mark must survive that, and survive the asking hook timing out first.
    @Test func humanOnlyMarkOutlivesTheHookThatAskedForIt() throws {
        let registry = FeedWaiterRegistry()
        let event = WorkstreamEvent(sessionId: "session", hookEventName: .permissionRequest,
            source: "claude", toolName: "Tool", toolInputJSON: "{}", requestId: "request")
        let asker = try #require(registry.register(requestID: "request", event: event, humanOnly: true))
        let joiner = try #require(registry.register(requestID: "request", event: event))
        _ = registry.finish(asker)

        #expect(registry.isHumanOnly("request"))
        let fromSocket = FeedWaiterRegistry.$replyIsFromSocket.withValue(true) {
            registry.resolve(requestID: "request", decision: .permission(.once))
        }
        #expect(fromSocket == nil)
        #expect(registry.isAwaiting("request"))
        #expect(registry.resolve(requestID: "request", decision: .permission(.deny)) != nil)
        _ = registry.finish(joiner)
    }

    @Test func humanOnlyAskCannotInheritAnEarlierSocketDecision() throws {
        let registry = FeedWaiterRegistry()
        let event = WorkstreamEvent(sessionId: "session", hookEventName: .permissionRequest,
            source: "claude", toolName: "Tool", toolInputJSON: "{}", requestId: "request")
        _ = try #require(registry.register(requestID: "request", event: event))
        let decided = FeedWaiterRegistry.$replyIsFromSocket.withValue(true) {
            registry.resolve(requestID: "request", decision: .question(selections: ["Approve"]))
        }
        #expect(decided != nil)
        #expect(registry.register(requestID: "request", event: event, humanOnly: true) == nil)
    }

    @Test func joiningAnOrdinaryRequestWithTheFlagMakesItHumanOnly() throws {
        let registry = FeedWaiterRegistry()
        let event = WorkstreamEvent(sessionId: "session", hookEventName: .permissionRequest,
            source: "claude", toolName: "Tool", toolInputJSON: "{}", requestId: "request")
        _ = try #require(registry.register(requestID: "request", event: event))
        _ = try #require(registry.register(requestID: "request", event: event, humanOnly: true))
        let fromSocket = FeedWaiterRegistry.$replyIsFromSocket.withValue(true) {
            registry.resolve(requestID: "request", decision: .permission(.once))
        }
        #expect(fromSocket == nil)
    }

    @Test func aMalformedHumanOnlyAskIsRefusedNotIgnored() async throws {
        // A push that does not wait (wait_timeout_seconds 0) has no request to
        // answer and takes the one-way lane, where the flag means nothing.
        for flag: Any in ["true", 1.5, ["yes"]] {
            var params: [String: Any] = ["wait_timeout_seconds": 5, "_human_only": flag]
            params["event"] = ["session_id": "s", "hook_event_name": "PermissionRequest", "_source": "claude",
                "tool_name": "Deploy", "_opencode_request_id": "malformed-human-only"]
            let line = try Self.requestLine(method: "feed.push", params: params)
            let response = try Self.decoded(await Task.detached { TerminalController.shared.handleSocketLine(line) }.value)
            #expect((response["error"] as? [String: Any])?["code"] as? String == "invalid_params")
        }
    }

    @Test func questionReplyOverTheSocketIsRefusedToo() async throws {
        let requestId = "human-only-question"
        defer { Self.resetFeedCoordinatorTestHooks() }
        let push = try await Self.pushBlockingPermission(requestId: requestId, humanOnly: true)
        for (method, extra) in [("feed.question.reply", ["selections": ["Approve"]] as [String: Any]),
                                ("feed.exit_plan.reply", ["mode": "autoAccept"])] {
            var params = extra
            params["request_id"] = requestId
            let line = try Self.requestLine(method: method, params: params)
            let response = try Self.decoded(await Task.detached { TerminalController.shared.handleSocketLine(line) }.value)
            #expect((response["error"] as? [String: Any])?["code"] as? String == "human_only")
        }
        FeedCoordinator.shared.deliverReply(requestId: requestId, decision: .permission(.deny))
        _ = await push.value
    }

    @Test func socketReplyStillAnswersAnOrdinaryRequest() async throws {
        let requestId = "socket-answerable-request"
        defer { Self.resetFeedCoordinatorTestHooks() }
        let push = try await Self.pushBlockingPermission(requestId: requestId, humanOnly: false)

        let socketReply = try await Self.socketPermissionReply(requestId: requestId)
        #expect((socketReply["result"] as? [String: Any])?["delivered"] as? Bool == true)

        let result = try #require(try Self.decoded(await push.value)["result"] as? [String: Any])
        #expect(result["status"] as? String == "resolved")
        #expect((result["decision"] as? [String: Any])?["mode"] as? String == "once")
    }
}
