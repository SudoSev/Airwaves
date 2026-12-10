import CoreWLAN
import Foundation

enum Band: String, CaseIterable, Identifiable, Codable, Sendable {
    case ghz2_4 = "2.4 GHz"
    case ghz5 = "5 GHz"
    case ghz6 = "6 GHz"

    var id: String { rawValue }
}

struct ScannedNetwork: Identifiable, Hashable, Codable, Sendable {
    var id: String
    /// Often nil: CoreWLAN only reports it with extra entitlements.
    let bssid: String?
    /// Highest 802.11 generation advertised in the beacon; nil when the IE data is unavailable.
    let generation: String?
    var isConnected = false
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

    /// Sort key: networks without SNR go last when ascending.
    var snrSortKey: Int { snr ?? Int.min }

    var frequencyMHz: Int {
        switch band {
        case .ghz2_4: return channelNumber == 14 ? 2484 : 2407 + 5 * channelNumber
        case .ghz5: return 5000 + 5 * channelNumber
        case .ghz6: return channelNumber == 2 ? 5935 : 5950 + 5 * channelNumber
        }
    }

    var signalPercent: Int { min(max(2 * (rssi + 100), 0), 100) }

    var bssidText: String { bssid ?? "—" }
    var modeText: String { generation ?? "—" }

    init(
        bssid: String? = nil,
        ssid rawSSID: String?,
        rssi: Int,
        noise: Int,
        channelNumber: Int,
        band: Band,
        channelWidthMHz: Int,
        security: String,
        generation: String? = nil
    ) {
        self.bssid = bssid
        self.generation = generation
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
            security: Self.securityLabel(supports: network.supportsSecurity),
            generation: Self.generation(from: network.informationElementData, band: band)
        )
    }

    /// Walks the 802.11 information elements (tag, length, payload); truncated data stops the walk instead of crashing.
    static func generation(from data: Data?, band: Band) -> String? {
        guard let data else { return nil }
        let bytes = [UInt8](data)
        var level = 0 // 0 legacy, 1 HT, 2 VHT, 3 HE, 4 EHT
        var i = 0
        while i + 2 <= bytes.count {
            let tag = bytes[i]
            let length = Int(bytes[i + 1])
            guard i + 2 + length <= bytes.count else { break }
            switch tag {
            case 45: level = max(level, 1)
            case 191: level = max(level, 2)
            case 255 where length >= 1:
                // Extension element: the first payload byte is the extension ID.
                switch bytes[i + 2] {
                case 35: level = max(level, 3)
                case 108: level = max(level, 4)
                default: break
                }
            default: break
            }
            i += 2 + length
        }
        switch level {
        case 4: return "Wi-Fi 7 (be)"
        case 3: return band == .ghz6 ? "Wi-Fi 6E (ax)" : "Wi-Fi 6 (ax)"
        case 2: return "Wi-Fi 5 (ac)"
        case 1: return "Wi-Fi 4 (n)"
        default: return "Legacy (a/g)"
        }
    }

    /// Case-insensitive substring match on SSID, BSSID, security and mode. An empty query matches everything.
    func matches(search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return [ssid, bssid ?? "", security, generation ?? ""].contains { $0.localizedCaseInsensitiveContains(query) }
    }

    /// Matches by BSSID when both sides have one, else by SSID and channel number.
    func isCurrentConnection(_ connection: Connection) -> Bool {
        if let bssid, let other = connection.bssid { return bssid.caseInsensitiveCompare(other) == .orderedSame }
        return !isHidden && ssid == connection.ssid && channelNumber == connection.channelNumber
    }

    /// What the Wi-Fi interface is currently associated with.
    struct Connection: Sendable {
        let ssid: String?
        let bssid: String?
        let channelNumber: Int?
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

    /// This network on another primary channel, for "what if" span math.
    func moved(to channel: Int) -> ScannedNetwork {
        ScannedNetwork(
            bssid: bssid, ssid: ssid, rssi: rssi, noise: noise, channelNumber: channel,
            band: band, channelWidthMHz: channelWidthMHz, security: security, generation: generation
        )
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

    static func markingConnected(_ networks: [ScannedNetwork], to connection: Connection) -> [ScannedNetwork] {
        networks.map { network in
            var network = network
            network.isConnected = network.isCurrentConnection(connection)
            return network
        }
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
