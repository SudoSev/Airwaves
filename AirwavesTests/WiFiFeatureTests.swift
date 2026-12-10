import Foundation
import Testing
@testable import Airwaves

struct WiFiNetworkDataTests {
    @Test(arguments: [
        (Band.ghz2_4, 1, 2412), (.ghz2_4, 6, 2437), (.ghz2_4, 14, 2484),
        (.ghz5, 36, 5180), (.ghz5, 165, 5825),
        (.ghz6, 1, 5955), (.ghz6, 2, 5935), (.ghz6, 5, 5975),
    ])
    func frequency(band: Band, channel: Int, mhz: Int) {
        #expect(mock(channel: channel, band: band).frequencyMHz == mhz)
    }

    @Test(arguments: [(-100, 0), (-75, 50), (-50, 100), (-30, 100), (-120, 0)])
    func signalPercent(rssi: Int, percent: Int) {
        #expect(mock(rssi: rssi).signalPercent == percent)
    }

    // Each element: tag, length, payload.
    private static let ht: [UInt8] = [45, 2, 0, 0]
    private static let vht: [UInt8] = [191, 1, 0]
    private static let he: [UInt8] = [255, 2, 35, 0]
    private static let eht: [UInt8] = [255, 2, 108, 0]
    private static let ssidIE: [UInt8] = [0, 3, 0x61, 0x62, 0x63]

    @Test func generationFromInformationElements() {
        func gen(_ bytes: [UInt8], _ band: Band = .ghz5) -> String? {
            ScannedNetwork.generation(from: Data(bytes), band: band)
        }
        #expect(gen(Self.ssidIE) == "Legacy (a/g)")
        #expect(gen(Self.ssidIE + Self.ht) == "Wi-Fi 4 (n)")
        #expect(gen(Self.ht + Self.vht) == "Wi-Fi 5 (ac)")
        #expect(gen(Self.ht + Self.vht + Self.he) == "Wi-Fi 6 (ax)")
        #expect(gen(Self.he, .ghz6) == "Wi-Fi 6E (ax)")
        #expect(gen(Self.he + Self.eht + Self.vht, .ghz6) == "Wi-Fi 7 (be)")
        #expect(ScannedNetwork.generation(from: nil, band: .ghz5) == nil)
    }

    @Test func truncatedInformationElementsDoNotCrash() {
        #expect(ScannedNetwork.generation(from: Data([255]), band: .ghz5) == "Legacy (a/g)")
        // Declared length runs past the end, so the HE element is ignored.
        #expect(ScannedNetwork.generation(from: Data(Self.ht + [255, 9, 35]), band: .ghz5) == "Wi-Fi 4 (n)")
        #expect(ScannedNetwork.generation(from: Data([255, 0]), band: .ghz5) == "Legacy (a/g)")
    }

    @Test func connectionMatching() {
        let withBSSID = mock(bssid: "AA:BB:CC:00:11:22", channel: 36)
        let withoutBSSID = mock(bssid: nil, ssid: "TestNet", channel: 36)
        #expect(withBSSID.isCurrentConnection(.init(ssid: "Other", bssid: "aa:bb:cc:00:11:22", channelNumber: 1)))
        #expect(!withBSSID.isCurrentConnection(.init(ssid: "TestNet", bssid: "00:11:22:33:44:55", channelNumber: 36)))
        #expect(withoutBSSID.isCurrentConnection(.init(ssid: "TestNet", bssid: nil, channelNumber: 36)))
        #expect(!withoutBSSID.isCurrentConnection(.init(ssid: "TestNet", bssid: nil, channelNumber: 40)))
    }

    @Test func search() {
        let n = mock(bssid: "00:11:22:33:44:55", ssid: "TestNet")
        #expect(n.matches(search: ""))
        #expect(n.matches(search: "testn"))
        #expect(n.matches(search: "22:33"))
        #expect(n.matches(search: "wpa2"))
        #expect(!n.matches(search: "nothing"))
    }
}

struct WiFiHistoryTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private let forever = HistoryPolicy(removeInactiveAfter: nil, keepHistoryFor: nil)

    @Test func mergeTracksActiveAndInactive() throws {
        let a = mock(bssid: "00:11:22:33:44:55", rssi: -50)
        let b = mock(bssid: "00:11:22:33:44:66", rssi: -70)
        var state = TrackedNetwork.merge([:], scan: [a, b], now: t0, policy: forever)
        state = TrackedNetwork.merge(state, scan: [mock(bssid: a.id, rssi: -60)], now: t0 + 10, policy: forever)

        let tracked = try #require(state[a.id])
        #expect(tracked.isActive && tracked.samples.count == 2)
        #expect(tracked.avgRSSI == -55 && tracked.minRSSI == -60 && tracked.maxRSSI == -50)
        #expect(tracked.firstSeen == t0 && tracked.lastSeen == t0 + 10)
        #expect(state[b.id]?.isActive == false)
        #expect(state[b.id]?.lastSeen == t0)
    }

    @Test func mergePrunesSamplesAndInactiveNetworks() {
        let a = mock(bssid: "00:11:22:33:44:55")
        let b = mock(bssid: "00:11:22:33:44:66")
        let policy = HistoryPolicy(removeInactiveAfter: 60, keepHistoryFor: 100)
        var state = TrackedNetwork.merge([:], scan: [a, b], now: t0, policy: policy)
        state = TrackedNetwork.merge(state, scan: [a], now: t0 + 50, policy: policy)
        #expect(state[b.id] != nil)
        state = TrackedNetwork.merge(state, scan: [a], now: t0 + 120, policy: policy)
        #expect(state[b.id] == nil)
        #expect(state[a.id]?.samples.map(\.date) == [t0 + 50, t0 + 120])
    }

    @Test func csvQuoting() {
        #expect(WiFiCSV.field("plain") == "plain")
        #expect(WiFiCSV.field("a,b") == "\"a,b\"")
        #expect(WiFiCSV.field("say \"hi\"") == "\"say \"\"hi\"\"\"")
        #expect(WiFiCSV.field("two\nlines") == "\"two\nlines\"")
    }

    @Test func csvRows() {
        let state = TrackedNetwork.merge([:], scan: [mock(ssid: "Test,Net")], now: t0, policy: forever)
        let lines = WiFiCSV.make(Array(state.values)).components(separatedBy: "\r\n")
        #expect(lines.count == 3 && lines[2].isEmpty)
        #expect(lines[1].hasPrefix("\"Test,Net\",,5 GHz,36,20,5180,"))
        #expect(lines[1].hasSuffix("1970-01-12T13:46:40Z,1970-01-12T13:46:40Z"))
    }
}
