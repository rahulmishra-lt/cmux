public import Foundation

/// The outcome of `surface.status.set` / `surface.status.clear`.
///
/// The coordinator signals `unavailable`; the app resolves the terminal surface,
/// stores or clears its status strip without changing focus, and returns this.
public enum ControlSurfaceStatusResolution: Sendable, Equatable {
    /// No TabManager resolved (`unavailable` / "TabManager not available").
    case tabManagerUnavailable
    /// No workspace resolved (`not_found` / "Workspace not found").
    case workspaceNotFound
    /// A `surface_id` was given but did not resolve (`not_found`).
    case surfaceNotFoundForID
    /// No `surface_id` was given and no terminal is focused (`not_found`).
    case noFocusedSurface
    /// The surface is not a terminal (`invalid_params`). Carries the surface id.
    case surfaceNotTerminal(UUID)
    /// The status was stored or cleared. Carries the echoed identity.
    case updated(windowID: UUID?, workspaceID: UUID, surfaceID: UUID)
}
