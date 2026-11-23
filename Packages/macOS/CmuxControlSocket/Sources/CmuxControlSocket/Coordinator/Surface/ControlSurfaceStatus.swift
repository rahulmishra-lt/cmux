/// The status an external harness shows above a terminal for
/// `surface.status.set`: a short summary, a lifecycle stage and a completion
/// fraction. `init` bounds every field, so the app can render it as is.
public struct ControlSurfaceStatus: Sendable, Equatable {
    /// The longest summary kept; the strip shows one truncated line.
    public static let maxTLDRLength = 200
    /// The longest stage label kept.
    public static let maxStageLength = 40

    /// The one-line summary (empty when not given).
    public let tldr: String
    /// The lifecycle stage label (empty when not given).
    public let stage: String
    /// The completion fraction in `0...1`, or `nil` for no completion bar.
    public let progress: Double?

    /// Creates a status, truncating the texts and clamping `progress` to `0...1`.
    ///
    /// - Parameters:
    ///   - tldr: The summary text.
    ///   - stage: The stage label.
    ///   - progress: The completion fraction (must be finite), or `nil`.
    public init(tldr: String, stage: String, progress: Double?) {
        self.tldr = String(tldr.prefix(Self.maxTLDRLength))
        self.stage = String(stage.prefix(Self.maxStageLength))
        self.progress = progress.map { min(max($0, 0), 1) }
    }
}
