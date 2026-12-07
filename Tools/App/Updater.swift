import Foundation
import Observation
import ToolsCore

/// Checks for a newer Version and applies an Update by rebuilding from the local checkout (ADR 0001).
/// The one place the app's update state lives, for the Settings screen and the Quick Panel.
@MainActor @Observable
final class Updater {
    static let remote = "https://github.com/feiteiradev/tools.git"

    /// nil when the bundle's version isn't a Version; such a build is never offered an Update.
    let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).flatMap { Version($0) }
    let commit = Bundle.main.object(forInfoDictionaryKey: "GitCommit") as? String ?? "?"
    /// Recorded by install.sh; nil when the app wasn't installed from a checkout.
    let checkoutPath = UserDefaults.standard.string(forKey: "checkoutPath")

    private(set) var decision: UpdateDecision?
    private(set) var isBusy = false
    /// The last check's or Update's error output.
    private(set) var error: String?

    var updateAvailable: Bool {
        if case .updateAvailable = decision { true } else { false }
    }

    /// A newer Version exists, whether or not the checkout lets it be applied.
    var newerVersionExists: Bool { decision != nil && decision != .upToDate }

    /// Checks now and then every 6 hours, for as long as the app runs.
    func startChecking() {
        Task {
            while true {
                await check()
                try? await Task.sleep(for: .seconds(6 * 60 * 60))
            }
        }
    }

    func check() async {
        guard let checkoutPath, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        await decide(checkoutPath)
    }

    /// Sets `decision` from the remote's tags and the checkout's state, or `error` if git fails.
    private func decide(_ checkoutPath: String) async {
        // Tags over https so it works without an ssh agent.
        let tags = await Self.git(checkoutPath, "ls-remote", "--tags", Self.remote)
        // Untracked files don't block: a fast-forward refuses to overwrite them anyway.
        let status = await Self.git(checkoutPath, "status", "--porcelain", "--untracked-files=no")
        let branch = await Self.git(checkoutPath, "branch", "--show-current")
        if let failed = [tags, status, branch].first(where: { !$0.ok }) {
            error = failed.output
            return
        }
        decision = updateDecision(installed: version, versions: Version.all(lsRemote: tags.output),
                                  branch: branch.output, checkoutIsClean: status.output.isEmpty)
        error = nil
    }

    /// Fast-forwards the checkout to the Version's tag and reruns install.sh, which quits and relaunches the app.
    /// Returns only on failure; the installed app is untouched and the output is shown.
    func update() async {
        guard let checkoutPath, updateAvailable, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        // The checkout may have changed since the last check.
        await decide(checkoutPath)
        guard error == nil, case .updateAvailable(let target) = decision else { return }
        for args in [["fetch", "-q", Self.remote, "refs/tags/\(target.tag):refs/tags/\(target.tag)"],
                     ["merge", "-q", "--ff-only", target.tag]] {
            let result = await Self.run("/usr/bin/git", ["-C", checkoutPath] + args)
            guard result.ok else { error = result.output; return }
        }
        let log = FileManager.default.temporaryDirectory.appending(path: "tools-update.log").path()
        // A login shell, as install.sh needs Homebrew's xcodegen on PATH and GUI apps get a minimal one.
        // install.sh writes to a file, not our pipe: it quits this app midway and must not die on a closed pipe.
        let result = await Self.run("/bin/zsh", ["-lc", #""$1/install.sh" > "$2" 2>&1 || { cat "$2"; exit 1; }"#, "zsh", checkoutPath, log])
        error = result.ok ? nil : result.output
    }

    /// Runs git directly in the checkout, so nothing a login shell prints can mix into its output.
    private nonisolated static func git(_ checkoutPath: String, _ args: String...) async -> (ok: Bool, output: String) {
        await run("/usr/bin/git", ["-C", checkoutPath] + args)
    }

    /// Runs `executable`, returning whether it succeeded and its combined output.
    private nonisolated static func run(_ executable: String, _ arguments: [String]) async -> (ok: Bool, output: String) {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(filePath: executable)
            process.arguments = arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do { try process.run() } catch { return (false, error.localizedDescription) }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let output = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return (process.terminationStatus == 0, output)
        }.value
    }
}
