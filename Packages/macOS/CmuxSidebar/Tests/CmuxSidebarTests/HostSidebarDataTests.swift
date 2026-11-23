import CmuxSwiftRender
import Foundation
import Testing

@testable import CmuxSidebar

@MainActor
@Suite("HostSidebarData")
struct HostSidebarDataTests {
    @Test func pushedValueJoinsTheContextAndBuiltInKeysWin() throws {
        let store = HostSidebarData()
        try store.set(key: "harness", jsonObject: ["sessions": [["name": "api"]]])
        try store.set(key: "clock", jsonObject: "spoofed")

        let merged = store.merged(into: ["clock": .string("12:00")])

        #expect(merged["harness"] == .object(["sessions": .array([.object(["name": .string("api")])])]))
        #expect(merged["clock"] == .string("12:00"))
    }

    @Test func clearRemovesTheValue() throws {
        let store = HostSidebarData()
        try store.set(key: "harness", jsonObject: 1)
        #expect(store.clear(key: "harness"))
        #expect(!store.clear(key: "harness"))
        #expect(store.merged(into: [:]).isEmpty)
    }

    @Test(arguments: ["", "Harness", "1st", "has-dash", "a.b", String(repeating: "a", count: 33)])
    func invalidKeyIsRejected(key: String) {
        let store = HostSidebarData()
        #expect(throws: HostSidebarDataError.invalidKey) { try store.set(key: key, jsonObject: 1) }
    }

    @Test func longestKeyIsAccepted() throws {
        try HostSidebarData().set(key: "a" + String(repeating: "_", count: 31), jsonObject: 1)
    }

    @Test func oversizedValueIsRejected() {
        let store = HostSidebarData()
        let oversized = String(repeating: "x", count: HostSidebarData.maxEncodedValueBytes)
        #expect(throws: HostSidebarDataError.valueTooLarge) { try store.set(key: "harness", jsonObject: oversized) }
        #expect(store.values.isEmpty)
    }

    @Test func nonJSONValueIsRejected() {
        #expect(throws: HostSidebarDataError.invalidJSON) {
            try HostSidebarData().set(key: "harness", jsonObject: Date())
        }
    }

    @Test func keyCountIsBoundedButExistingKeysStillUpdate() throws {
        let store = HostSidebarData()
        for index in 0..<HostSidebarData.maxKeyCount { try store.set(key: "k\(index)", jsonObject: index) }
        #expect(throws: HostSidebarDataError.tooManyKeys) { try store.set(key: "extra", jsonObject: 1) }
        try store.set(key: "k0", jsonObject: "updated")
        #expect(store.values["k0"] == .string("updated"))
    }
}
