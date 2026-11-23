import Foundation

/// `cmux sidebar data set|clear`: push a JSON value that custom sidebars read
/// as `data.<key>` (`sidebar.data.set` / `sidebar.data.clear`).
extension CMUXCLI {
    func runSidebarDataCommand(rest: [String], client: SocketClient, jsonOutput: Bool) throws {
        let usage = "Usage: cmux sidebar data set <key> <json|->  |  cmux sidebar data clear <key>"
        guard let verb = rest.first?.lowercased(), verb == "set" || verb == "clear" else {
            throw CLIError(message: usage)
        }
        let arguments = Array(rest.dropFirst())
        guard arguments.count == (verb == "set" ? 2 : 1) else { throw CLIError(message: usage) }
        let key = arguments[0]
        var params: [String: Any] = ["key": key]
        if verb == "set" {
            // `-` reads the JSON from stdin, for values too long for an argument.
            let text = arguments[1] == "-"
                ? String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
                : arguments[1]
            guard let value = try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) else {
                throw CLIError(message: "sidebar data set: the value for '\(key)' is not valid JSON")
            }
            params["json"] = value
        }
        let payload = try client.sendV2(method: "sidebar.data.\(verb)", params: params)
        print(jsonOutput ? jsonString(payload) : "OK \(key)")
    }
}
