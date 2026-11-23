import Foundation

/// `cmux surface status set|clear`: the status strip an external harness shows
/// above a terminal (`surface.status.set` / `surface.status.clear`). The
/// selector defaults to the caller's surface, like `surface resume`.
extension CMUXCLI {
    func runSurfaceStatusCommand(
        rest: [String],
        client: SocketClient,
        jsonOutput: Bool,
        idFormat: CLIIDFormat,
        windowOverride: String?
    ) throws {
        guard let verb = rest.first?.lowercased(), verb == "set" || verb == "clear" else {
            throw CLIError(message: "surface status requires a subcommand: set or clear")
        }
        let target = try surfaceResumeTarget(Array(rest.dropFirst()), client: client, windowOverride: windowOverride)
        var params = target.params
        var remaining = target.remaining
        if verb == "set" {
            let (tldr, afterTLDR) = parseOption(remaining, name: "--tldr")
            let (stage, afterStage) = parseOption(afterTLDR, name: "--stage")
            let (progress, afterProgress) = parseOption(afterStage, name: "--progress")
            remaining = afterProgress
            if let tldr { params["tldr"] = tldr }
            if let stage { params["stage"] = stage }
            if let progress {
                guard let fraction = Double(progress), fraction.isFinite else {
                    throw CLIError(message: "surface status set: --progress must be a number between 0 and 1, got '\(progress)'")
                }
                params["progress"] = fraction
            }
        }
        if let unexpected = remaining.first {
            throw CLIError(message: "surface status \(verb): unexpected argument '\(unexpected)'")
        }
        let payload = try client.sendV2(method: "surface.status.\(verb)", params: params)
        printV2Payload(payload, jsonOutput: jsonOutput, idFormat: idFormat, fallbackText: v2OKSummary(payload, idFormat: idFormat))
    }
}
