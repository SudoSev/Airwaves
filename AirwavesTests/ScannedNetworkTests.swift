import CoreWLAN
import Testing
@testable import Airwaves

func mock(
    bssid: String? = nil,
    ssid: String? = "TestNet",
    rssi: Int = -50,
    noise: Int = -90,
    channel: Int = 36,
    band: Band = .ghz5,
    width: Int = 20
) -> ScannedNetwork {
    ScannedNetwork(
        bssid: bssid, ssid: ssid, rssi: rssi, noise: noise,
        channelNumber: channel, band: band, channelWidthMHz: width, security: "WPA2"
    )
}

struct ScannedNetworkTests {
    @Test(arguments: [(20, 2.0), (40, 4.0), (80, 8.0), (160, 16.0)])
    func spectrumSpanHalfWidth(width: Int, half: Double) {
        let n = mock(channel: 36, band: .ghz5, width: width)
        let center = Double(n.centerChannel)
        #expect(n.spectrumSpan == (center - half)...(center + half))
    }

    struct CenterCase: Sendable {
        let band: Band, channel: Int, width: Int, center: Int
    }

    @Test(arguments: [
        CenterCase(band: .ghz2_4, channel: 6, width: 20, center: 6),
        CenterCase(band: .ghz5, channel: 44, width: 20, center: 44),
        CenterCase(band: .ghz2_4, channel: 1, width: 40, center: 3),
        CenterCase(band: .ghz2_4, channel: 7, width: 40, center: 9),
        CenterCase(band: .ghz2_4, channel: 8, width: 40, center: 6),
        CenterCase(band: .ghz2_4, channel: 11, width: 40, center: 9),
        CenterCase(band: .ghz5, channel: 157, width: 40, center: 159),
        CenterCase(band: .ghz5, channel: 36, width: 80, center: 42),
        CenterCase(band: .ghz5, channel: 40, width: 80, center: 42),
        CenterCase(band: .ghz5, channel: 44, width: 80, center: 42),
        CenterCase(band: .ghz5, channel: 48, width: 80, center: 42),
        CenterCase(band: .ghz5, channel: 100, width: 80, center: 106),
        CenterCase(band: .ghz5, channel: 149, width: 80, center: 155),
        CenterCase(band: .ghz5, channel: 36, width: 160, center: 50),
        CenterCase(band: .ghz5, channel: 100, width: 160, center: 114),
        CenterCase(band: .ghz5, channel: 149, width: 160, center: 163),
        CenterCase(band: .ghz6, channel: 1, width: 80, center: 7),
        CenterCase(band: .ghz6, channel: 37, width: 160, center: 47),
    ])
    func centerChannel(c: CenterCase) {
        #expect(mock(channel: c.channel, band: c.band, width: c.width).centerChannel == c.center)
    }

    @Test func bandFilter() {
        let all = [mock(band: .ghz2_4), mock(band: .ghz5), mock(band: .ghz6), mock(band: .ghz5)].map {
            TrackedNetwork(network: $0, samples: [], firstSeen: .now, lastSeen: .now, isActive: true)
        }
        #expect(TrackedNetwork.filter(all, band: nil, search: "").count == 4)
        #expect(TrackedNetwork.filter(all, band: .ghz5, search: "").count == 2)
        #expect(TrackedNetwork.filter(all, band: .ghz6, search: "").map(\.network.band) == [.ghz6])
        #expect(TrackedNetwork.filter(all, band: .ghz5, search: "nothing").isEmpty)
    }

    @Test func snr() {
        #expect(mock(rssi: -60, noise: 0).snr == nil)
        #expect(mock(rssi: -60, noise: -90).snr == 30)
    }

    @Test(arguments: [
        (Set<CWSecurity>([.wpa3Personal, .wpa2Personal]), "WPA3"),
        (Set<CWSecurity>([.wpa2Personal, .wpa3Transition]), "WPA2"),
        (Set<CWSecurity>([.wpa2Enterprise, .wpaPersonal]), "WPA2"),
        (Set<CWSecurity>([.wpaEnterprise, .WEP]), "WPA"),
        (Set<CWSecurity>([.dynamicWEP]), "WEP"),
        (Set<CWSecurity>([.none]), "Open"),
        (Set<CWSecurity>(), "Other"),
    ])
    func securityLabel(supported: Set<CWSecurity>, label: String) {
        #expect(ScannedNetwork.securityLabel(supports: supported.contains) == label)
    }

    @Test func fallbackID() {
        #expect(mock(bssid: "00:11:22:33:44:55").id == "00:11:22:33:44:55")
        #expect(mock(bssid: nil, channel: 36, width: 80).id == "TestNet-5 GHz-36-80")
    }

    @Test func hiddenSSID() {
        #expect(mock(ssid: nil).isHidden)
        #expect(mock(ssid: "").ssid == "<Hidden Network>")
        #expect(!mock(ssid: "TestNet").isHidden)
    }

    @Test func duplicateIDsGetSuffixes() {
        let result = ScannedNetwork.assigningUniqueIDs([
            mock(rssi: -70), mock(rssi: -40), mock(rssi: -55),
        ])
        #expect(result.map(\.rssi) == [-40, -55, -70])
        #expect(result.map(\.id) == ["TestNet-5 GHz-36-20", "TestNet-5 GHz-36-20#2", "TestNet-5 GHz-36-20#3"])
    }
}

struct LabelSelectionTests {
    @Test func skipsHiddenAndOverlapping() {
        let a = mock(bssid: "a", ssid: "Strong", rssi: -40, channel: 36)
        let overlap = mock(bssid: "b", ssid: "Collides", rssi: -42, channel: 36)
        let hidden = mock(bssid: "c", ssid: nil, rssi: -30, channel: 149)
        let far = mock(bssid: "d", ssid: "Far", rssi: -60, channel: 149)
        let ids = labelledIDs([a, overlap, hidden, far], band: .ghz5, plotSize: CGSize(width: 800, height: 400))
        #expect(ids == ["a", "d"])
    }
}
