internal import Foundation

/// The per-surface status strip (`surface.status.set` / `surface.status.clear`):
/// an external harness shows a summary, a stage and a completion bar above a
/// terminal. Nothing is persisted; the harness pushes again after a restart.
extension ControlCommandCoordinator {
    /// `surface.status.set` — replace the surface's status strip. Fields left
    /// out are cleared, so the caller always sends the whole status.
    func surfaceStatusSet(_ params: [String: JSONValue]) -> ControlCallResult {
        let tldr = string(params, "tldr")
        let stage = string(params, "stage")
        let progress = double(params, "progress")
        if hasNonNull(params, "progress"), progress?.isFinite != true {
            return .err(code: "invalid_params", message: "progress must be a number between 0 and 1", data: nil)
        }
        guard tldr != nil || stage != nil || progress != nil else {
            return .err(code: "invalid_params", message: "Provide at least one of tldr, stage, or progress", data: nil)
        }
        return surfaceStatusApply(
            params,
            status: ControlSurfaceStatus(tldr: tldr ?? "", stage: stage ?? "", progress: progress)
        )
    }

    /// `surface.status.clear` — remove the surface's status strip.
    func surfaceStatusClear(_ params: [String: JSONValue]) -> ControlCallResult {
        surfaceStatusApply(params, status: nil)
    }

    private func surfaceStatusApply(
        _ params: [String: JSONValue],
        status: ControlSurfaceStatus?
    ) -> ControlCallResult {
        let routing = routingSelectors(params)
        let resolution = context?.controlSurfaceSetStatus(
            routing: routing,
            surfaceID: uuid(params, "surface_id"),
            hasSurfaceIDParam: params["surface_id"] != nil,
            status: status
        ) ?? .tabManagerUnavailable
        switch resolution {
        case .tabManagerUnavailable:
            return .err(code: "unavailable", message: "TabManager not available", data: nil)
        case .workspaceNotFound:
            return .err(code: "not_found", message: "Workspace not found", data: nil)
        case .surfaceNotFoundForID:
            return .err(code: "not_found", message: "Surface not found for the given surface_id", data: nil)
        case .noFocusedSurface:
            return .err(code: "not_found", message: "No focused surface", data: nil)
        case .surfaceNotTerminal(let id):
            return .err(
                code: "invalid_params",
                message: "Surface is not a terminal",
                data: .object(["surface_id": .string(id.uuidString)])
            )
        case .updated(let windowID, let workspaceID, let surfaceID):
            return .ok(.object([
                "workspace_id": .string(workspaceID.uuidString),
                "workspace_ref": ref(.workspace, workspaceID),
                "surface_id": .string(surfaceID.uuidString),
                "surface_ref": ref(.surface, surfaceID),
                "window_id": orNull(windowID?.uuidString),
                "window_ref": ref(.window, windowID),
            ]))
        }
    }
}
