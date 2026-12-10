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

struct ProviderReportTests {
    @Test func listsStepsAndLimitsSpeedTestsToFive() {
        let steps = StepID.allCases.map { StepResult(id: $0, status: .pass, detail: "ok \($0.title)", durationMs: 0) }
        let tests = (0..<7).map { _ in SpeedTestResult(date: .now, output: NetworkQualityOutput(dlThroughput: 100_000_000)) }
        let text = ProviderReport.text(date: .now, verdict: .online, steps: steps, speedTests: tests)
        #expect(text.contains("Online\n- Network connection: ok Network connection"))
        #expect(text.components(separatedBy: "100.0 Mbps down").count - 1 == 5)
        #expect(ProviderReport.text(date: .now, verdict: .online, steps: steps, speedTests: []).hasSuffix("No speed tests yet"))
    }
}
