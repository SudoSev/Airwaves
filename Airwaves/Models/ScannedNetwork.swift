import CoreWLAN
import Foundation

enum Band: String, CaseIterable, Identifiable, Sendable {
    case ghz2_4 = "2.4 GHz"
    case ghz5 = "5 GHz"
    case ghz6 = "6 GHz"

    var id: String { rawValue }
}

struct ScannedNetwork: Identifiable, Hashable, Sendable {
    var id: String
    let ssid: String
    let isHidden: Bool
    let rssi: Int
    let noise: Int
    /// Primary (control) channel, as reported by CoreWLAN.
    let channelNumber: Int
    let band: Band
    let channelWidthMHz: Int
    let security: String

    var snr: Int? {
        noise != 0 ? rssi - noise : nil
    }

    init(
        bssid: String? = nil,
        ssid rawSSID: String?,
        rssi: Int,
        noise: Int,
        channelNumber: Int,
        band: Band,
        channelWidthMHz: Int,
        security: String
    ) {
        isHidden = rawSSID?.isEmpty ?? true
        ssid = isHidden ? "<Hidden Network>" : rawSSID!
        self.rssi = rssi
        self.noise = noise
        self.channelNumber = channelNumber
        self.band = band
        self.channelWidthMHz = channelWidthMHz
        self.security = security
        // BSSID is usually nil without special entitlements; fall back to a composite key.
        id = bssid ?? "\(ssid)-\(band.rawValue)-\(channelNumber)-\(channelWidthMHz)"
    }

    /// Returns nil when the band is unknown: such networks cannot be placed on any chart, so they are dropped.
    init?(network: CWNetwork) {
        let band: Band
        switch network.wlanChannel?.channelBand {
        case .band2GHz: band = .ghz2_4
        case .band5GHz: band = .ghz5
        case .band6GHz: band = .ghz6
        default: return nil
        }

        let widthMHz: Int
        switch network.wlanChannel?.channelWidth {
        case .width40MHz: widthMHz = 40
        case .width80MHz: widthMHz = 80
        case .width160MHz: widthMHz = 160
        default: widthMHz = 20
        }

        self.init(
            bssid: network.bssid,
            ssid: network.ssid,
            rssi: network.rssiValue,
            noise: network.noiseMeasurement,
            channelNumber: network.wlanChannel?.channelNumber ?? 0,
            band: band,
            channelWidthMHz: widthMHz,
            security: Self.securityLabel(supports: network.supportsSecurity)
        )
    }

    static func securityLabel(supports: (CWSecurity) -> Bool) -> String {
        // CoreWLAN also reports .wpa3Transition for plain WPA2 networks, so it does not count as WPA3.
        if supports(.wpa3Personal) || supports(.wpa3Enterprise) { return "WPA3" }
        if supports(.wpa2Personal) || supports(.wpa2Enterprise) { return "WPA2" }
        if supports(.wpaPersonal) || supports(.wpaEnterprise) { return "WPA" }
        if supports(.WEP) || supports(.dynamicWEP) { return "WEP" }
        if supports(.none) { return "Open" }
        return "Other"
    }

    /// Center channel of the full bandwidth; CoreWLAN only reports the primary channel.
    var centerChannel: Int {
        guard channelWidthMHz > 20 else { return channelNumber }
        switch band {
        case .ghz2_4:
            // shortcut: macOS does not expose the secondary offset; assume above for ch 1-7, below for 8-14. Upgrade if an API appears.
            return channelNumber <= 7 ? channelNumber + 2 : channelNumber - 2
        case .ghz5, .ghz6:
            let n = channelWidthMHz / 5
            let base = band == .ghz6 ? 1 : (channelNumber >= 149 ? 149 : 36)
            return base + ((channelNumber - base) / n) * n + (n - 4) / 2
        }
    }

    /// Channel-number span occupied on the chart (1 channel step = 5 MHz).
    var spectrumSpan: ClosedRange<Double> {
        let half = Double(channelWidthMHz) / 10
        return (Double(centerChannel) - half)...(Double(centerChannel) + half)
    }

    static func filter(_ networks: [ScannedNetwork], by band: Band?) -> [ScannedNetwork] {
        guard let band else { return networks }
        return networks.filter { $0.band == band }
    }

    /// Sorts strongest first and suffixes repeated IDs (#2, #3...) so identical-looking APs stay separate rows.
    static func assigningUniqueIDs(_ networks: [ScannedNetwork]) -> [ScannedNetwork] {
        var counts: [String: Int] = [:]
        return networks.sorted { $0.rssi > $1.rssi }.map { network in
            var network = network
            let count = counts[network.id, default: 0] + 1
            counts[network.id] = count
            if count > 1 { network.id += "#\(count)" }
            return network
        }
    }
}
