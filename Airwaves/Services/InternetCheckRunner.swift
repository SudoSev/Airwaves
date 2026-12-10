import Foundation
import Network
import os

enum InternetCheckRunner {
    /// Runs the steps in order, reporting each as it finishes. Returns the final list.
    static func run(onStep: @MainActor (StepResult) -> Void) async -> [StepResult] {
        var results: [StepResult] = []
        for id in StepID.allCases {
            let connectionFailed = results.first?.status == .fail
            let result = connectionFailed ? StepResult(id: id, status: .skipped, detail: "Skipped", durationMs: 0) : await timed(id)
            results.append(result)
            await onStep(result)
        }
        // A router that ignores ping is harmless when the web works.
        if let router = results.firstIndex(where: { $0.id == .router }), results[router].status == .fail,
           results.first(where: { $0.id == .web })?.status == .pass {
            results[router] = StepResult(id: .router, status: .warn, detail: "Router does not answer ping", durationMs: results[router].durationMs)
            await onStep(results[router])
        }
        return results
    }

    private static func timed(_ id: StepID) async -> StepResult {
        let start = ContinuousClock.now
        let (status, detail) = switch id {
        case .connection: await checkConnection()
        case .router: await checkRouter()
        case .internet: await checkInternet()
        case .dns: await checkDNS()
        case .web: await checkWeb()
        }
        let elapsed = start.duration(to: .now).components
        let ms = Int(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000)
        return StepResult(id: id, status: status, detail: detail, durationMs: ms)
    }

    private static func ms(_ value: Double?) -> String { value.map { "\(Int($0.rounded())) ms" } ?? "no reply" }

    private static func checkConnection() async -> (StepStatus, String) {
        let monitor = NWPathMonitor()
        let updates = AsyncStream<NWPath> { continuation in
            monitor.pathUpdateHandler = { continuation.yield($0) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: .global())
        }
        guard let path = await updates.first(where: { _ in true }), path.status == .satisfied else { return (.fail, "No network connection") }
        let kind = path.usesInterfaceType(.wifi) ? "Wi-Fi" : path.usesInterfaceType(.wiredEthernet) ? "Ethernet"
            : path.usesInterfaceType(.cellular) ? "Cellular" : "Other"
        var detail = "Connected via \(kind)"
        if path.isConstrained { detail += ", Low Data Mode on" }
        if path.isExpensive { detail += ", metered" }
        return (.pass, detail)
    }

    private static func checkRouter() async -> (StepStatus, String) {
        guard let gateway = await DefaultRoute.current()?.gateway else { return (.fail, "No router found") }
        guard let ping = await Ping.ping(gateway, count: 3), ping.isReachable else { return (.fail, "No reply from \(gateway)") }
        return (ping.lossPercent > 0 ? .warn : .pass, "Replies in \(ms(ping.averageMs)), \(ping.received) of \(ping.sent) packets")
    }

    private static func checkInternet() async -> (StepStatus, String) {
        async let cloudflare = Ping.ping("1.1.1.1", count: 3)
        async let google = Ping.ping("8.8.8.8", count: 3)
        let pings = await [cloudflare, google]
        let detail = "Cloudflare \(ms(pings[0]?.averageMs)), Google \(ms(pings[1]?.averageMs))"
        guard pings.contains(where: { $0?.isReachable == true }) else { return (.fail, detail) }
        let lossy = pings.contains { ($0?.lossPercent ?? 100) > 0 }
        let slow = pings.contains { ($0?.averageMs ?? 0) > 150 }
        return (lossy || slow ? .warn : .pass, detail)
    }

    private static func checkDNS() async -> (StepStatus, String) {
        // getaddrinfo cannot be cancelled, so race it against a timer and let a late result be dropped.
        let resolved: Bool = await withCheckedContinuation { continuation in
            let finished = OSAllocatedUnfairLock(initialState: false)
            let finish: @Sendable (Bool) -> Void = { value in
                if !finished.withLock({ let was = $0; $0 = true; return was }) { continuation.resume(returning: value) }
            }
            DispatchQueue.global().async {
                var info: UnsafeMutablePointer<addrinfo>?
                let code = getaddrinfo("www.apple.com", nil, nil, &info)
                if info != nil { freeaddrinfo(info) }
                finish(code == 0)
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) { finish(false) }
        }
        return resolved ? (.pass, "Resolved www.apple.com") : (.fail, "Could not resolve www.apple.com")
    }

    private static func checkWeb() async -> (StepStatus, String) {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.timeoutIntervalForRequest = 5
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        let portal = (StepStatus.warn, "Sign-in page may be required (captive portal)")
        do {
            let (data, _) = try await session.data(from: URL(string: "https://www.apple.com/library/test/success.html")!)
            return String(decoding: data, as: UTF8.self).contains("Success") ? (.pass, "Loaded www.apple.com over HTTPS") : portal
        } catch let error as URLError {
            // Portals break TLS, or redirect to plain http which App Transport Security refuses.
            let tlsCodes: Set<URLError.Code> = [.secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
                .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot, .appTransportSecurityRequiresSecureConnection]
            return tlsCodes.contains(error.code) ? portal : (.fail, error.localizedDescription)
        } catch {
            return (.fail, error.localizedDescription)
        }
    }
}
