import Foundation
import Testing
@testable import Airwaves

struct WiFiHealthTests {
    private func tracked(_ network: ScannedNetwork, connected: Bool = false, active: Bool = true) -> TrackedNetwork {
        var network = network
        network.isConnected = connected
        let now = Date(timeIntervalSince1970: 1_000_000)
        return TrackedNetwork(network: network, samples: [], firstSeen: now, lastSeen: now, isActive: active)
    }

    private func mine(rssi: Int = -48, noise: Int = -95) -> TrackedNetwork {
        tracked(mock(bssid: "AA:00", ssid: "Harbor 5G", rssi: rssi, noise: noise, channel: 36, width: 80), connected: true)
    }

    @Test(arguments: [
        (-48, "Your Wi-Fi is in good shape."), (-60, "Your Wi-Fi is in good shape."),
        (-61, "Your Wi-Fi is okay."), (-75, "Your Wi-Fi is okay."), (-76, "Your Wi-Fi signal is weak."),
    ])
    func headlineTiers(rssi: Int, headline: String) {
        #expect(WiFiHealth(tracked: [mine(rssi: rssi)]).headline == headline)
    }

    @Test func sentenceUsesNoiseAndName() {
        #expect(WiFiHealth(tracked: [mine()]).sentence.hasPrefix("Harbor 5G has a strong signal and very little noise"))
        #expect(WiFiHealth(tracked: [mine(noise: -60)]).sentence == "Harbor 5G has a strong signal.")
    }

    @Test func noConnection() {
        let health = WiFiHealth(tracked: [tracked(mock(ssid: "Copper Lane 5G"))])
        #expect(health.headline == "No Wi-Fi connection found.")
        #expect(health.sentence == "Connect to a Wi-Fi network to see how it is doing.")
        #expect(health.overlapping.isEmpty)
    }

    @Test func overlapCounting() {
        let clear = WiFiHealth(tracked: [mine(), tracked(mock(bssid: "BB:00", ssid: "Far", channel: 149, width: 80))])
        #expect(clear.overlapHeadline == "You're on 5 GHz, and your channel is clear." && clear.overlapSentence?.hasPrefix("You're on channel ") == true)

        let weak = tracked(mock(bssid: "BB:01", ssid: "Copper Lane 5G", rssi: -74, channel: 36))
        let one = WiFiHealth(tracked: [mine(), weak])
        #expect(one.overlapHeadline == "You're on 5 GHz, and one neighbor shares part of your channel.")
        #expect(one.overlapSentence == "Copper Lane 5G is on channel 36 too, but at -74 dBm it is too weak to slow you down.")

        let strong = tracked(mock(bssid: "BB:02", ssid: "Maple Street", rssi: -55, channel: 44))
        let many = WiFiHealth(tracked: [mine(), weak, strong])
        #expect(many.overlapHeadline == "You're on 5 GHz, and 2 neighbors share part of your channel.")
        #expect(many.strongestOverlap?.ssid == "Maple Street")
        #expect(many.overlapSentence == "Maple Street is on channel 44 too and strong enough to compete for airtime.")
    }

    @Test func overlapIgnoresHiddenInactiveAndOtherBands() {
        let hidden = tracked(mock(bssid: "BB:03", ssid: nil, channel: 36))
        let inactive = tracked(mock(bssid: "BB:04", ssid: "Lantern 5", channel: 36), active: false)
        let otherBand = tracked(mock(bssid: "BB:05", ssid: "Willow Mesh", channel: 6, band: .ghz2_4))
        #expect(WiFiHealth(tracked: [mine(), hidden, inactive, otherBand]).overlapping.isEmpty)
    }
}

extension WiFiHealthTests {
    private func neighbor(_ bssid: String, _ name: String, channel: Int, rssi: Int = -55, band: Band = .ghz5, width: Int = 20) -> TrackedNetwork {
        tracked(mock(bssid: bssid, ssid: name, rssi: rssi, channel: channel, band: band, width: width))
    }

    @Test func suggestsQuieterChannel() {
        let busy = WiFiHealth(tracked: [mine(), neighbor("BB:10", "Copper Lane 5G", channel: 36), neighbor("BB:11", "Maple Street", channel: 44)])
        #expect(busy.quieterChannel != nil)
        #expect(busy.quieterSentence?.hasPrefix("Channel \(busy.quieterChannel!) is quieter.") == true)
    }

    @Test func noSuggestionWhenCurrentIsBest() {
        let me = tracked(mock(bssid: "AA:01", ssid: "Harbor 2.4", rssi: -50, channel: 6, band: .ghz2_4), connected: true)
        let ring = [1, 6, 11].map { neighbor("C:\($0)", "Ring \($0)", channel: $0, band: .ghz2_4) }
        #expect(WiFiHealth(tracked: [me] + ring).quieterChannel == nil)
        #expect(WiFiHealth(tracked: [mine()]).quieterChannel == nil)
    }

    @Test func twoPointFourSuggestsOnlyOneSixEleven() {
        let me = tracked(mock(bssid: "AA:01", ssid: "Harbor 2.4", rssi: -50, channel: 6, band: .ghz2_4, width: 20), connected: true)
        let rival = neighbor("BB:20", "Copper Lane", channel: 6, band: .ghz2_4)
        #expect([1, 11].contains(WiFiHealth(tracked: [me, rival]).quieterChannel ?? 0))
    }

    @Test func bandTips() {
        let on24 = tracked(mock(bssid: "AA:02", ssid: "Harbor 2.4", rssi: -50, channel: 1, band: .ghz2_4), connected: true)
        #expect(WiFiHealth(tracked: [on24]).sentence.hasSuffix(" For faster speeds, try your router's 5 GHz network."))
        #expect(WiFiHealth(tracked: [mine(rssi: -80)]).sentence.hasSuffix(" 2.4 GHz reaches farther, if your router offers it."))
    }
}
