import Foundation

struct PingResult: Sendable, Equatable {
    let sent: Int
    let received: Int
    let averageMs: Double?

    var lossPercent: Double { sent > 0 ? Double(sent - received) / Double(sent) * 100 : 100 }
    var isReachable: Bool { received > 0 }
}

enum Ping {
    static func parse(_ output: String) -> PingResult? {
        // "3 packets transmitted, 3 packets received, 0.0% packet loss" (also "3 received")
        guard let counts = output.firstMatch(of: /(\d+) packets transmitted, (\d+) (?:packets )?received/),
              let sent = Int(counts.1), let received = Int(counts.2) else { return nil }
        // "round-trip min/avg/max/stddev = 10.1/12.3/15.0/2.0 ms"; absent when nothing replied
        let average = output.firstMatch(of: /= [\d.]+\/([\d.]+)\//).flatMap { Double($0.1) }
        return PingResult(sent: sent, received: received, averageMs: average)
    }

    static func ping(_ host: String, count: Int = 3, timeoutSeconds: Int = 3) async -> PingResult? {
        guard let output = try? await Shell.run("/sbin/ping", ["-c", "\(count)", "-t", "\(timeoutSeconds)", "-q", host]) else { return nil }
        return parse(output)
    }
}
