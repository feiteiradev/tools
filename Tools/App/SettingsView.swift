import SwiftUI
import ToolsCore

/// The Settings window (⌘,): installed Version and commit, Update status, and the Update button.
struct SettingsView: View {
    @Environment(Updater.self) private var updater

    private var status: String {
        if updater.checkoutPath == nil { return "Updates need the app installed with install.sh from a checkout." }
        if updater.isBusy { return "Working…" }
        switch updater.decision {
        case nil: return "Not checked yet."
        case .upToDate: return "Up to date."
        case .updateAvailable(let version): return "Update available: \(version)"
        case .blocked(let version, .localChanges): return "\(version) is available, but the checkout has local changes. Commit or discard them first."
        case .blocked(let version, .notOnMain(let branch)):
            return "\(version) is available, but the checkout is on \(branch.isEmpty ? "no branch" : "the branch \(branch)"). Switch it to main first."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("tools").font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.text)
            Text("Version \(updater.version?.description ?? "?") (\(updater.commit))")
                .font(.system(size: 13)).foregroundStyle(Theme.secondaryText).textSelection(.enabled)
            Text(status).font(.system(size: 13)).foregroundStyle(Theme.text)
            if let error = updater.error {
                ScrollView {
                    Text(error).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.danger)
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 200).padding(10)
                .background(Theme.field, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.fieldEdge))
            }
            HStack {
                Spacer()
                Button("Check now") { Task { await updater.check() } }
                    .buttonStyle(.glass)
                Button("Update") { Task { await updater.update() } }
                    .buttonStyle(.glassProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
                    .disabled(!updater.updateAvailable || updater.isBusy)
            }
            .controlSize(.large)
            .disabled(updater.checkoutPath == nil)
        }
        .padding(20)
        .frame(width: 460)
        .containerBackground(.thinMaterial, for: .window)
        .buttonBorderShape(.capsule)
    }
}
