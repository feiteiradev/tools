import Foundation

public enum SavedSessionError: Error, Equatable {
    case noSessionID
    case sessionNotFound(String)
}

/// Finds the session ID in a bare ID or the `claude --resume <id>` line that `exit` prints.
public func parseSessionID(_ pastedText: String) throws -> String {
    guard let match = pastedText.firstMatch(of: /[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}/) else {
        throw SavedSessionError.noSessionID
    }
    return String(match.output.0).lowercased()
}
