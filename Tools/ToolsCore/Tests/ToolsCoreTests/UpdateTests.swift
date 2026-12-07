import Testing
import ToolsCore

@Test func upToDateWhenInstalledVersionIsTheNewestTag() {
    #expect(updateDecision(installed: "1.0.0", tags: ["v0.9.0", "v1.0.0"], checkoutIsClean: true) == .upToDate)
    #expect(updateDecision(installed: "1.0.0", tags: [], checkoutIsClean: true) == .upToDate)
}

@Test func updateAvailableTargetsTheNewestTag() {
    let decision = updateDecision(installed: "1.0.0", tags: ["v1.0.0", "v1.2.0", "v1.1.0"], checkoutIsClean: true)
    #expect(decision == .updateAvailable(Version("1.2.0")!))
}

@Test func blockedWhenCheckoutHasLocalChanges() {
    #expect(updateDecision(installed: "1.0.0", tags: ["v1.1.0"], checkoutIsClean: false) == .blocked(Version("1.1.0")!))
    #expect(updateDecision(installed: "1.1.0", tags: ["v1.1.0"], checkoutIsClean: false) == .upToDate)
}

@Test func versionsCompareNumerically() {
    #expect(updateDecision(installed: "1.9.0", tags: ["v1.9.0", "v1.10.0"], checkoutIsClean: true) == .updateAvailable(Version("1.10.0")!))
    #expect(Version("1.10.0")!.tag == "v1.10.0")
}

@Test func tagsThatAreNotVersionsAreIgnored() {
    let tags = ["v1.0.0", "v2.0.0^{}", "release-9", "9.0.0", "v3.0", "v4.0.0-beta", "vx.y.z"]
    #expect(updateDecision(installed: "1.0.0", tags: tags, checkoutIsClean: true) == .upToDate)
}
