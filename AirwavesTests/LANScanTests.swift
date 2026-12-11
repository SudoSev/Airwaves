import Testing
@testable import Airwaves

struct LANScanTests {
    @Test func parsesARPKeepingOnlyUsableEntries() {
        let output = """
        ? (192.0.2.1) at 0:11:2:aa:bb:cc on en0 ifscope [ethernet]
        ? (192.0.2.7) at (incomplete) on en0 ifscope [ethernet]
        ? (192.0.2.255) at ff:ff:ff:ff:ff:ff on en0 ifscope [ethernet]
        ? (224.0.0.251) at 1:0:5e:0:0:fb on en0 ifscope permanent [ethernet]
        ? (192.0.2.20) at AA:BB:CC:DD:EE:0F on en0 ifscope [ethernet]
        """
        let entries = LANScan.parseARP(output)
        #expect(entries.map(\.ip) == ["192.0.2.1", "192.0.2.20"])
        #expect(entries.map(\.mac) == ["00:11:02:aa:bb:cc", "aa:bb:cc:dd:ee:0f"])
    }

    @Test func slash24HostRange() throws {
        let subnet = LANScan.subnet(address: try #require(LANScan.ipv4("192.0.2.77")), prefix: 24)
        #expect(subnet.cidr == "192.0.2.0/24")
        #expect(subnet.hosts.count == 254)
        #expect(LANScan.string(subnet.hosts.first!) == "192.0.2.1")
        #expect(LANScan.string(subnet.hosts.last!) == "192.0.2.254")
    }

    @Test func slash25HostRange() throws {
        let subnet = LANScan.subnet(address: try #require(LANScan.ipv4("198.51.100.200")), prefix: 25)
        #expect(subnet.cidr == "198.51.100.128/25")
        #expect(subnet.hosts.count == 126)
        #expect(LANScan.string(subnet.hosts.first!) == "198.51.100.129")
        #expect(LANScan.string(subnet.hosts.last!) == "198.51.100.254")
    }

    @Test func slash22UsesFullRange() throws {
        let subnet = LANScan.subnet(address: try #require(LANScan.ipv4("198.51.101.92")), prefix: 22)
        #expect(subnet.cidr == "198.51.100.0/22")
        #expect(subnet.hosts.count == 1022)
        #expect(LANScan.string(subnet.hosts.last!) == "198.51.103.254")
    }

    @Test func slash16ClampsToContainingSlash20() throws {
        let subnet = LANScan.subnet(address: try #require(LANScan.ipv4("198.51.100.9")), prefix: 16)
        #expect(subnet.cidr == "198.51.96.0/20")
        #expect(subnet.hosts.count == 4094)
    }

    @Test func detectsRandomizedMACs() {
        #expect(LANScan.isPrivateMAC("02:11:22:33:44:55"))
        #expect(LANScan.isPrivateMAC("da:11:22:33:44:55"))
        #expect(!LANScan.isPrivateMAC("00:11:22:33:44:55"))
        #expect(!LANScan.isPrivateMAC(""))
    }

    @Test func looksUpVendorFromMAC() {
        #expect(LANScan.vendor(forMAC: "f0:d1:a9:11:22:33") == "Apple")
        #expect(LANScan.vendor(forMAC: "0:e:58:1:2:3") == "Sonos")
        #expect(LANScan.vendor(forMAC: "f2:d1:a9:11:22:33") == nil)
        #expect(LANScan.vendor(forMAC: "") == nil)
    }

    @Test func ipSortKeyIsNumeric() {
        let nine = LANDevice(ip: "192.0.2.9", hostname: "", mac: "", latencyMs: nil, tags: [])
        let ten = LANDevice(ip: "192.0.2.10", hostname: "", mac: "", latencyMs: nil, tags: [])
        #expect(nine.ipSortKey < ten.ipSortKey)
    }
}
