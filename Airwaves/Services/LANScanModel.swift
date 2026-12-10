import Foundation
import Observation

@MainActor @Observable
final class LANScanModel {
    /// Shared so a running or finished scan survives switching tools in the sidebar.
    static let shared = LANScanModel()

    enum Phase { case idle, scanning, noNetwork }

    private(set) var phase = Phase.idle
    private(set) var interface: String?
    private(set) var subnet: LANSubnet?
    private(set) var router: String?
    private(set) var ownIP: String?
    private(set) var probed = 0
    private(set) var devices: [LANDevice] = []
    private(set) var lastScan: Date?
    private var task: Task<Void, Never>?

    func scan() {
        task?.cancel()
        phase = .scanning
        probed = 0
        task = Task { await run() }
    }

    func stop() {
        task?.cancel()
        phase = .idle
    }

    // A cancelled run never touches state again: stop() or the next scan() owns it.
    private func run() async {
        guard let route = await DefaultRoute.current(), let name = route.interface,
              let local = LANScan.ipv4Address(of: name) else {
            if !Task.isCancelled { phase = .noNetwork }
            return
        }
        guard !Task.isCancelled else { return }
        let subnet = LANScan.subnet(address: local.address, prefix: local.prefix)
        let ownIP = LANScan.string(local.address)
        let ips = subnet.hosts.map(LANScan.string)
        interface = name
        self.subnet = subnet
        router = route.gateway
        self.ownIP = ownIP

        let responders = await LANScan.sweep(ips) { [self] done in
            if !Task.isCancelled { probed = done }
        }
        let arpOutput = (try? await Shell.run("/usr/sbin/arp", ["-an", "-i", name])) ?? ""
        guard !Task.isCancelled else { return }

        let inRange = Set(ips)
        let macs = Dictionary(
            LANScan.parseARP(arpOutput).filter { inRange.contains($0.ip) }.map { ($0.ip, $0.mac) },
            uniquingKeysWith: { first, _ in first }
        )
        let latencies = Dictionary(
            responders.compactMap { r in r.ms.map { (r.ip, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        let found = Set(responders.map(\.ip)).union(macs.keys)

        let names = await withTaskGroup(of: (String, String).self) { group in
            for ip in found { group.addTask { (ip, await LANScan.hostname(for: ip)) } }
            var names: [String: String] = [:]
            for await (ip, name) in group { names[ip] = name }
            return names
        }
        guard !Task.isCancelled else { return }

        devices = found.map { ip in
            let mac = macs[ip] ?? ""
            let tags = [
                ip == ownIP ? "This Mac" : nil,
                ip == route.gateway ? "Router" : nil,
                LANScan.isPrivateMAC(mac) ? LANScan.privateAddressTag : nil,
            ].compactMap { $0 }
            return LANDevice(ip: ip, hostname: names[ip] ?? "", mac: mac, latencyMs: latencies[ip], tags: tags)
        }.sorted { $0.ipSortKey < $1.ipSortKey }
        lastScan = Date()
        phase = .idle
    }
}
