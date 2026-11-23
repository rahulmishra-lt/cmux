import Foundation
import Testing
@testable import CmuxControlSocket

@MainActor
@Suite("ControlCommandCoordinator surface status")
struct ControlCommandCoordinatorSurfaceStatusTests {
    @Test func setBoundsTextAndClampsProgress() {
        let (coordinator, context) = makeCoordinator()
        _ = coordinator.handle(ControlRequest(id: .int(1), method: "surface.status.set", params: [
            "tldr": .string(String(repeating: "t", count: 300)),
            "stage": .string(String(repeating: "s", count: 60)),
            "progress": .double(1.7),
        ]))

        #expect(context.status?.tldr.count == ControlSurfaceStatus.maxTLDRLength)
        #expect(context.status?.stage.count == ControlSurfaceStatus.maxStageLength)
        #expect(context.status?.progress == 1)
    }

    @Test func setKeepsMissingProgressAbsent() {
        let (coordinator, context) = makeCoordinator()
        _ = coordinator.handle(ControlRequest(id: .int(1), method: "surface.status.set", params: [
            "stage": .string("review"),
        ]))

        #expect(context.status == ControlSurfaceStatus(tldr: "", stage: "review", progress: nil))
    }

    @Test(arguments: [
        [:],
        ["progress": .string("half")],
        ["progress": .string("nan")],
    ] as [[String: JSONValue]])
    func setRejectsEmptyOrNonNumericStatus(params: [String: JSONValue]) {
        let (coordinator, context) = makeCoordinator()
        let result = coordinator.handle(
            ControlRequest(id: .int(1), method: "surface.status.set", params: params)
        )

        guard case .err(let code, _, _)? = result else {
            Issue.record("expected invalid_params, got \(String(describing: result))")
            return
        }
        #expect(code == "invalid_params")
        #expect(context.statusCalls == 0)
    }

    @Test func clearForwardsNilStatus() {
        let (coordinator, context) = makeCoordinator()
        context.status = ControlSurfaceStatus(tldr: "old", stage: "", progress: nil)
        _ = coordinator.handle(ControlRequest(id: .int(1), method: "surface.status.clear", params: [:]))

        #expect(context.statusCalls == 1)
        #expect(context.status == nil)
    }

    private func makeCoordinator() -> (ControlCommandCoordinator, FakeSurfaceControlCommandContext) {
        let context = FakeSurfaceControlCommandContext()
        return (ControlCommandCoordinator(context: context), context)
    }
}

/// Inert default for the fakes that do not exercise the status strip.
extension ControlSurfaceContext {
    func controlSurfaceSetStatus(
        routing: ControlRoutingSelectors,
        surfaceID: UUID?,
        hasSurfaceIDParam: Bool,
        status: ControlSurfaceStatus?
    ) -> ControlSurfaceStatusResolution { .tabManagerUnavailable }
}
