import CmuxSwiftRender
@testable import CmuxSwiftRenderUI
import Testing

/// Host-pushed keys (`sidebar.data.set`): a `.js` sidebar reads one as
/// `data.<key>()`, before it is pushed, while it is set and after it is cleared.
@MainActor
struct JSSidebarPushedDataTests {
    private let source = """
    sidebar(() => Text(() => "sessions: " + (data.harness()?.sessions?.length ?? 0)))
    """

    private func text(_ engine: JSSidebarEngine) -> String? {
        engine.rootId.flatMap { engine.store?.node($0) }?.string("text")
    }

    @Test func pushedKeyIsReadableAndAClearedKeyReadsAsNull() {
        let engine = JSSidebarEngine()
        let dispatch = SidebarActionDispatch { _ in }
        let pushed: SwiftValue = .object(["sessions": .array([.string("api"), .string("web")])])

        engine.sync(source: source, dataContext: [:], dispatch: dispatch)
        #expect(text(engine) == "sessions: 0")
        engine.sync(source: source, dataContext: ["harness": pushed], dispatch: dispatch)
        #expect(text(engine) == "sessions: 2")
        engine.sync(source: source, dataContext: [:], dispatch: dispatch)
        #expect(text(engine) == "sessions: 0")
    }

    @Test func guardedPushedKeyValidatesWithoutASampleValue() {
        #expect(SidebarJSRuntime.validate(source: source, state: CustomSidebarValidator.defaultDataContext) == nil)
    }
}
