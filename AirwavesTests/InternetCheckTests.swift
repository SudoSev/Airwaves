import Testing
@testable import Airwaves

struct InternetCheckTests {
    private func verdict(_ connection: StepStatus = .pass, router: StepStatus = .pass, internet: StepStatus = .pass,
                         dns: StepStatus = .pass, web: StepStatus = .pass) -> InternetVerdict {
        let statuses: [(StepID, StepStatus)] = [(.connection, connection), (.router, router), (.internet, internet), (.dns, dns), (.web, web)]
        return InternetVerdict(steps: statuses.map { StepResult(id: $0, status: $1, detail: "", durationMs: 0) })
    }

    @Test func allPassIsOnline() { #expect(verdict() == .online) }
    @Test func routerBlockingPingButWebWorksIsOnline() { #expect(verdict(router: .fail) == .online) }
    @Test func internetWarnIsSlow() { #expect(verdict(internet: .warn) == .slow) }
    @Test func webWarnIsSignInRequired() { #expect(verdict(web: .warn) == .signInRequired) }
    @Test func dnsFailWithPingsOkIsDNS() { #expect(verdict(dns: .fail, web: .fail) == .dnsBroken) }
    @Test func pingsFailWithRouterOkIsNoInternet() { #expect(verdict(internet: .fail, dns: .fail, web: .fail) == .noInternet) }
    @Test func routerAndPingsFailIsRouterUnreachable() { #expect(verdict(router: .fail, internet: .fail, dns: .fail, web: .fail) == .routerUnreachable) }
    @Test func noConnectionIsNotConnected() {
        #expect(verdict(.fail, router: .skipped, internet: .skipped, dns: .skipped, web: .skipped) == .notConnected)
    }
    @Test func webFailWithEverythingElseOkIsWebsitesBlocked() { #expect(verdict(web: .fail) == .websitesBlocked) }
}
