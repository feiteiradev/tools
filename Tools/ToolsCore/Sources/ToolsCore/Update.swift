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

    /// The Versions in `git ls-remote --tags` output, whose lines look like "<sha>\trefs/tags/v1.0.0".
    /// Peeled "^{}" lines, tags that aren't Versions and any other line are skipped.
    public static func all(lsRemote output: String) -> [Version] {
        output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\t")
            guard fields.count == 2, fields[1].hasPrefix("refs/tags/") else { return nil }
            return Version(tag: String(fields[1].dropFirst("refs/tags/".count)))
        }
    }

    public var description: String { parts.map(String.init).joined(separator: ".") }
    public var tag: String { "v\(description)" }

    public static func < (a: Version, b: Version) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
}

public enum UpdateDecision: Equatable, Sendable {
    case upToDate
    case updateAvailable(Version)
    /// A newer Version exists, but the checkout isn't in a state to fast-forward to it safely.
    case blocked(Version, UpdateBlock)
}

/// Why an Update can't be applied.
public enum UpdateBlock: Equatable, Sendable {
    /// Uncommitted changes to tracked files.
    case localChanges
    /// The checkout is on another branch (empty when HEAD is detached); an Update only fast-forwards `main`.
    case notOnMain(String)
}

/// Decides whether to offer an Update, from the installed Version (nil when unknown), the remote's Versions,
/// and the checkout's current branch and clean state.
public func updateDecision(installed: Version?, versions: [Version], branch: String, checkoutIsClean: Bool) -> UpdateDecision {
    guard let newest = versions.max(), let installed, newest > installed else { return .upToDate }
    if !checkoutIsClean { return .blocked(newest, .localChanges) }
    if branch != "main" { return .blocked(newest, .notOnMain(branch)) }
    return .updateAvailable(newest)
}
