import Foundation

extension SwiftValue {
    /// Reads a `JSONSerialization` object as a value tree.
    ///
    /// Whole numbers become `.int`, other numbers `.double`, JSON `null`
    /// becomes `.null`. Returns `nil` when `jsonObject` is not a JSON type.
    public init?(jsonObject: Any) {
        switch jsonObject {
        case is NSNull:
            self = .null
        case let number as NSNumber:
            // JSON true/false arrive as CFBoolean; `as? Bool` would also match 0 and 1.
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else if let whole = Int(exactly: number.doubleValue) {
                self = .int(whole)
            } else {
                self = .double(number.doubleValue)
            }
        case let text as String:
            self = .string(text)
        case let items as [Any]:
            var values: [SwiftValue] = []
            for item in items {
                guard let value = SwiftValue(jsonObject: item) else { return nil }
                values.append(value)
            }
            self = .array(values)
        case let fields as [String: Any]:
            var values: [String: SwiftValue] = [:]
            for (name, field) in fields {
                guard let value = SwiftValue(jsonObject: field) else { return nil }
                values[name] = value
            }
            self = .object(values)
        default:
            return nil
        }
    }
}
