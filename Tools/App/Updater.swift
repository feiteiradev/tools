import Foundation
import Observation
import ToolsCore

/// Checks for a newer Version and applies an Update by rebuilding from the local checkout (ADR 0001).
/// The one place the app's update state lives, for the About screen and the Quick Panel.
@MainActor @Observable
final class Updater {
    static let remote = "https://github.com/feiteiradev/tools.git"

    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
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

    /// Checks now and then every 6 hours.
    func startChecking() {
        Task {
            while !Task.isCancelled {
                await check()
                try? await Task.sleep(for: .seconds(6 * 60 * 60))
            }
        }
    }

    func check() async {
        guard let checkoutPath, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        // Tags over https so it works without an ssh agent; via a login shell, as GUI apps have a minimal PATH.
        let tags = await Self.shell("git ls-remote --tags \(Self.remote)")
        let status = await Self.shell("git -C \"$1\" status --porcelain", checkoutPath)
        guard tags.ok, status.ok else {
            error = tags.ok ? status.output : tags.output
            return
        }
        // Lines look like "<sha>\trefs/tags/v1.0.0".
        let names = tags.output.split(separator: "\n").compactMap { $0.split(separator: "\t").last.map { String($0.replacing("refs/tags/", with: "")) } }
        decision = updateDecision(installed: version, tags: names, checkoutIsClean: status.output.isEmpty)
        error = nil
    }

    /// Fast-forwards the checkout to the Version's tag and reruns install.sh, which quits and relaunches the app.
    /// Returns only on failure; the installed app is untouched and the output is shown.
    func update() async {
        guard let checkoutPath, case .updateAvailable(let target) = decision, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let log = FileManager.default.temporaryDirectory.appending(path: "tools-update.log").path()
        // install.sh writes to a file, not our pipe: it quits this app midway and must not die on a closed pipe.
        let script = """
            set -e
            cd "$1"
            [[ -z $(git status --porcelain) ]] || { echo "The checkout at $1 has local changes."; exit 1; }
            git fetch -q \(Self.remote) "refs/tags/$2:refs/tags/$2"
            git merge -q --ff-only "$2"
            ./install.sh > "$3" 2>&1 || { cat "$3"; exit 1; }
            """
        let result = await Self.shell(script, checkoutPath, target.tag, log)
        error = result.ok ? nil : result.output
    }

    /// Runs `script` in a login shell with `args` as $1, $2…, returning whether it succeeded and its combined output.
    private nonisolated static func shell(_ script: String, _ args: String...) async -> (ok: Bool, output: String) {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(filePath: "/bin/zsh")
            process.arguments = ["-lc", script, "zsh"] + args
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
