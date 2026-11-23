public import CmuxSwiftRender
import Foundation

/// Why a pushed sidebar value was refused.
public enum HostSidebarDataError: Error, Equatable {
    case invalidKey
    case invalidJSON
    case valueTooLarge
    case tooManyKeys
}

/// Values an external tool pushes for custom sidebars to read as
/// `data.<key>` (`sidebar.data.set` / `sidebar.data.clear`).
///
/// Kept in memory only: the tool pushes again after an app restart.
@MainActor
public final class HostSidebarData {
    /// The app-wide store the socket writes and the sidebar context reads.
    public static let shared = HostSidebarData()

    /// Largest accepted value, measured as encoded JSON.
    public static let maxEncodedValueBytes = 256 * 1024
    /// Most keys held at once, so pushed data stays bounded.
    public static let maxKeyCount = 32

    public private(set) var values: [String: SwiftValue] = [:]

    public init() {}

    /// Whether `key` is a lowercase identifier of at most 32 characters
    /// (`[a-z][a-z0-9_]{0,31}`).
    public nonisolated static func isValidKey(_ key: String) -> Bool {
        key.wholeMatch(of: /[a-z][a-z0-9_]{0,31}/) != nil
    }

    /// Stores a `JSONSerialization` object under `key`, replacing any earlier value.
    public func set(key: String, jsonObject: Any) throws(HostSidebarDataError) {
        guard Self.isValidKey(key) else { throw .invalidKey }
        // SwiftValue first: it rejects what is not JSON, which JSONSerialization
        // would raise an Objective-C exception on instead of throwing.
        guard let value = SwiftValue(jsonObject: jsonObject),
              let encoded = try? JSONSerialization.data(withJSONObject: jsonObject, options: [.fragmentsAllowed])
        else { throw .invalidJSON }
        guard encoded.count <= Self.maxEncodedValueBytes else { throw .valueTooLarge }
        guard values[key] != nil || values.count < Self.maxKeyCount else { throw .tooManyKeys }
        values[key] = value
    }

    /// Removes `key`; returns whether a value was stored.
    @discardableResult
    public func clear(key: String) -> Bool {
        values.removeValue(forKey: key) != nil
    }

    /// Adds the pushed values to a sidebar data context. A built-in key wins,
    /// so a pushed value can never replace live workspace data.
    public func merged(into builtIn: [String: SwiftValue]) -> [String: SwiftValue] {
        builtIn.merging(values) { builtInValue, _ in builtInValue }
    }
}
