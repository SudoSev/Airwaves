import Foundation

struct LANDevice: Identifiable, Codable, Sendable, Equatable {
    let ip: String
    let hostname: String // empty when reverse lookup found nothing
    let mac: String // empty when the device only answered ping
    let latencyMs: Double? // nil when it only appeared in the ARP table
    let tags: [String]

    var id: String { ip }
    var ipSortKey: UInt32 { LANScan.ipv4(ip) ?? 0 }
    var displayName: String { hostname.isEmpty ? LANScan.vendor(forMAC: mac) ?? "Unknown" : hostname }
    var latencySort: Double { latencyMs ?? .infinity }
}

struct LANSubnet: Sendable, Equatable {
    let network: UInt32
    let prefix: Int
    let hosts: [UInt32]

    var cidr: String { "\(LANScan.string(network))/\(prefix)" }
}

enum LANScan {
    static let privateAddressTag = "Private address"

    static func ipv4(_ string: String) -> UInt32? {
        let octets = string.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard octets.count == 4 else { return nil }
        return octets.reduce(0) { $0 << 8 | UInt32($1) }
    }

    static func string(_ address: UInt32) -> String {
        "\(address >> 24).\(address >> 16 & 255).\(address >> 8 & 255).\(address & 255)"
    }

    /// Host range of the subnet, network and broadcast addresses excluded.
    static func subnet(address: UInt32, prefix: Int) -> LANSubnet {
        // shortcut: prefixes shorter than /24 are clamped to the /24 holding this Mac, larger subnets would take too long; upgrade with a smarter sweep
        let prefix = max(prefix, 24)
        let mask = UInt32.max << (32 - prefix)
        let network = address & mask
        let broadcast = network | ~mask
        let hosts = prefix >= 31 ? [] : Array((network + 1)...(broadcast - 1))
        return LANSubnet(network: network, prefix: prefix, hosts: hosts)
    }

    /// Complete entries only; skips "(incomplete)", broadcast and multicast. MACs come out as lowercase two-digit octets.
    static func parseARP(_ output: String) -> [(ip: String, mac: String)] {
        output.split(separator: "\n").compactMap { line in
            guard let match = line.firstMatch(of: /\((\d+\.\d+\.\d+\.\d+)\) at ((?:[0-9a-fA-F]{1,2}:){5}[0-9a-fA-F]{1,2}) on/) else { return nil }
            let mac = match.2.split(separator: ":")
                .map { String(repeating: "0", count: 2 - $0.count) + $0.lowercased() }
                .joined(separator: ":")
            guard mac != "ff:ff:ff:ff:ff:ff", !mac.hasPrefix("01:00:5e") else { return nil }
            return (String(match.1), mac)
        }
    }

    /// Randomized MACs (phones) set the locally-administered bit of the first octet.
    static func isPrivateMAC(_ mac: String) -> Bool {
        guard let first = UInt8(mac.prefix(2), radix: 16) else { return false }
        return first & 0x02 != 0
    }

    private static let vendors: [String: String] = {
        guard let url = Bundle.main.url(forResource: "oui", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        return Dictionary(text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t", maxSplits: 1)
            return parts.count == 2 ? (String(parts[0]), String(parts[1])) : nil
        }, uniquingKeysWith: { first, _ in first })
    }()

    /// Manufacturer from the IEEE prefix; nil for randomized MACs and unknown prefixes. Accepts arp's short octets ("0:e:58:1:2:3").
    static func vendor(forMAC mac: String) -> String? {
        let octets = mac.split(separator: ":").map { String(repeating: "0", count: max(0, 2 - $0.count)) + $0.uppercased() }
        guard octets.count == 6, !isPrivateMAC(octets.joined(separator: ":")) else { return nil }
        return vendors[octets.prefix(3).joined()]
    }

    static func ipv4Address(of interface: String) -> (address: UInt32, prefix: Int)? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(first) }
        func value(_ address: UnsafeMutablePointer<sockaddr>) -> UInt32 {
            address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
        }
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard String(cString: entry.pointee.ifa_name) == interface,
                  let addr = entry.pointee.ifa_addr, addr.pointee.sa_family == sa_family_t(AF_INET),
                  let mask = entry.pointee.ifa_netmask else { continue }
            return (value(addr), value(mask).nonzeroBitCount)
        }
        return nil
    }

    /// Pings every address, at most 32 at a time. Returns the responders with their latency.
    static func sweep(
        _ ips: [String],
        progress: @escaping @MainActor @Sendable (Int) -> Void
    ) async -> [(ip: String, ms: Double?)] {
        await withTaskGroup(of: (ip: String, ms: Double?)?.self) { group in
            var pending = ips.makeIterator()
            for _ in 0..<min(32, ips.count) {
                if let ip = pending.next() { group.addTask { await probe(ip) } }
            }
            var done = 0
            var found: [(ip: String, ms: Double?)] = []
            while let result = await group.next() {
                done += 1
                if let result { found.append(result) }
                await progress(done)
                if Task.isCancelled {
                    group.cancelAll()
                } else if let ip = pending.next() {
                    group.addTask { await probe(ip) }
                }
            }
            return found
        }
    }

    private static func probe(_ ip: String) async -> (ip: String, ms: Double?)? {
        guard let result = await Ping.ping(ip, count: 1, timeoutSeconds: 1), result.isReachable else { return nil }
        return (ip, result.averageMs)
    }

    /// Empty when there is no PTR record. getnameinfo blocks, so it runs on a GCD thread instead of the cooperative pool.
    static func hostname(for ip: String) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                guard inet_pton(AF_INET, ip, &addr.sin_addr) == 1 else { return continuation.resume(returning: "") }
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                let status = withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                        getnameinfo($0, socklen_t(MemoryLayout<sockaddr_in>.size), &host, socklen_t(host.count), nil, 0, NI_NAMEREQD)
                    }
                }
                continuation.resume(returning: status == 0 ? host.withUnsafeBufferPointer { String(cString: $0.baseAddress!) } : "")
            }
        }
    }
}
