import Testing
import ToolsCore

private func v(_ text: String) -> Version { Version(text)! }

private func decide(_ installed: String, _ versions: [String], branch: String = "main", clean: Bool = true) -> UpdateDecision {
    updateDecision(installed: Version(installed), versions: versions.map(v), branch: branch, checkoutIsClean: clean)
}

@Test func upToDateWhenInstalledVersionIsTheNewestTag() {
    #expect(decide("1.0.0", ["0.9.0", "1.0.0"]) == .upToDate)
    #expect(decide("1.0.0", []) == .upToDate)
}

@Test func updateAvailableTargetsTheNewestTag() {
    #expect(decide("1.0.0", ["1.0.0", "1.2.0", "1.1.0"]) == .updateAvailable(v("1.2.0")))
}

@Test func blockedWhenCheckoutHasLocalChanges() {
    #expect(decide("1.0.0", ["1.1.0"], clean: false) == .blocked(v("1.1.0"), .localChanges))
    #expect(decide("1.1.0", ["1.1.0"], clean: false) == .upToDate)
}

@Test func blockedWhenCheckoutIsNotOnMain() {
    #expect(decide("1.0.0", ["1.1.0"], branch: "feature") == .blocked(v("1.1.0"), .notOnMain("feature")))
    // A detached HEAD has no branch name.
    #expect(decide("1.0.0", ["1.1.0"], branch: "") == .blocked(v("1.1.0"), .notOnMain("")))
    #expect(decide("1.1.0", ["1.1.0"], branch: "feature") == .upToDate)
}

@Test func localChangesAreReportedBeforeTheBranch() {
    #expect(decide("1.0.0", ["1.1.0"], branch: "feature", clean: false) == .blocked(v("1.1.0"), .localChanges))
}

@Test func unknownInstalledVersionIsNeverOfferedAnUpdate() {
    #expect(updateDecision(installed: nil, versions: [v("1.1.0")], branch: "main", checkoutIsClean: true) == .upToDate)
}

@Test func versionsCompareNumerically() {
    #expect(decide("1.9.0", ["1.9.0", "1.10.0"]) == .updateAvailable(v("1.10.0")))
    #expect(v("1.10.0").tag == "v1.10.0")
}

@Test func lsRemoteLinesParseToVersions() {
    let output = """
        a1\trefs/tags/v1.0.0
        b2\trefs/tags/v1.10.0
        c3\trefs/tags/v1.10.0^{}
        d4\trefs/tags/v2.0.0^{}
        e5\trefs/tags/release-9
        f6\trefs/tags/9.0.0
        a7\trefs/tags/v3.0
        b8\trefs/tags/v4.0.0-beta
        c9\trefs/heads/v5.0.0
        Welcome back! (junk from a login shell)
        v6.0.0

        """
    #expect(Version.all(lsRemote: output) == [Version("1.0.0")!, Version("1.10.0")!])
}
