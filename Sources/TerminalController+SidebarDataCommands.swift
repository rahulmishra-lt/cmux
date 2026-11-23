import CmuxSidebar
import Foundation

/// `sidebar.data.set {key, json}` / `sidebar.data.clear {key}`: an external
/// tool pushes a JSON value that custom sidebars read as `data.<key>`.
extension TerminalController {
    func v2SidebarData(method: String, params: [String: Any]) -> V2CallResult {
        guard let key = params["key"] as? String, HostSidebarData.isValidKey(key) else {
            return .err(code: "invalid_params", message: "\(method) requires key matching [a-z][a-z0-9_]{0,31}", data: nil)
        }
        if method == "sidebar.data.clear" {
            return .ok(["key": key, "cleared": HostSidebarData.shared.clear(key: key)])
        }
        guard let json = params["json"] else {
            return .err(code: "invalid_params", message: "sidebar.data.set requires json (any JSON value)", data: nil)
        }
        do {
            try HostSidebarData.shared.set(key: key, jsonObject: json)
        } catch {
            return .err(code: "invalid_params", message: Self.sidebarDataMessage(for: error), data: ["key": key])
        }
        return .ok(["key": key])
    }

    private static func sidebarDataMessage(for error: HostSidebarDataError) -> String {
        switch error {
        case .invalidKey: "key must match [a-z][a-z0-9_]{0,31}"
        case .invalidJSON: "json must be a JSON value"
        case .valueTooLarge: "json is larger than \(HostSidebarData.maxEncodedValueBytes / 1024) KB"
        case .tooManyKeys: "at most \(HostSidebarData.maxKeyCount) keys can be set; clear one first"
        }
    }
}
