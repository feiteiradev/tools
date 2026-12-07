/// A Version: major.minor.patch, compared numerically.
public struct Version: Comparable, Sendable, CustomStringConvertible {
    public let parts: [Int]

    /// Accepts "1.2.3"; anything else is not a Version.
    public init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, parts.allSatisfy({ $0 != nil }) else { return nil }
        self.parts = parts.map { $0! }
    }

    /// Accepts a git tag "v1.2.3"; any other tag is not a Version.
    public init?(tag: String) {
        guard tag.hasPrefix("v") else { return nil }
        self.init(String(tag.dropFirst()))
    }

    public var description: String { parts.map(String.init).joined(separator: ".") }
    public var tag: String { "v\(description)" }

    public static func < (a: Version, b: Version) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
}

public enum UpdateDecision: Equatable, Sendable {
    case upToDate
    case updateAvailable(Version)
    /// A newer Version exists, but the checkout has local changes, so it can't be applied.
    case blocked(Version)
}

/// Decides whether to offer an Update, from the installed Version, the remote's tag names and whether the checkout is clean.
public func updateDecision(installed: String, tags: [String], checkoutIsClean: Bool) -> UpdateDecision {
    guard let newest = tags.compactMap(Version.init(tag:)).max(),
          let installed = Version(installed), newest > installed else { return .upToDate }
    return checkoutIsClean ? .updateAvailable(newest) : .blocked(newest)
}
