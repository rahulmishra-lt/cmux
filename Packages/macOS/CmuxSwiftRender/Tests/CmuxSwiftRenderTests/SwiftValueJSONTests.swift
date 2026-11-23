import Foundation
import Testing
@testable import CmuxSwiftRender

struct SwiftValueJSONTests {
    private func value(_ json: String) throws -> SwiftValue? {
        SwiftValue(jsonObject: try JSONSerialization.jsonObject(with: Data(json.utf8), options: [.fragmentsAllowed]))
    }

    @Test func nestedJSONKeepsItsTypes() throws {
        let decoded = try value(#"{"sessions":[{"name":"api","done":0.5,"count":1,"ok":true,"note":null}]}"#)
        #expect(decoded == .object(["sessions": .array([.object([
            "name": .string("api"),
            "done": .double(0.5),
            "count": .int(1),
            "ok": .bool(true),
            "note": .null,
        ])])]))
    }

    @Test func scalarFragmentsDecode() throws {
        #expect(try value("3") == .int(3))
        #expect(try value("false") == .bool(false))
        #expect(try value(#""idle""#) == .string("idle"))
    }

    @Test func nonJSONObjectIsRejected() {
        #expect(SwiftValue(jsonObject: Date()) == nil)
        #expect(SwiftValue(jsonObject: ["at": Date()]) == nil)
    }
}
