import Foundation

enum SignalTier: Sendable {
    case good, fair, weak

    init(rssi: Int) {
        self = rssi >= -60 ? .good : rssi >= -75 ? .fair : .weak
    }

    var label: String {
        switch self {
        case .good: "Strong"
        case .fair: "OK"
        case .weak: "Weak"
        }
    }
}

/// Plain-language verdict on the connected network, derived from the tracked networks.
struct WiFiHealth: Sendable {
    /// Neighbors weaker than this barely affect the connected network.
    static let weakNeighborRSSI = -70
    /// Neighbors weaker than this do not count against a candidate channel.
    private static let audibleNeighborRSSI = -80

    let connected: TrackedNetwork?
    /// Active, named networks on the connected band whose spectrum overlaps the connected one, strongest first.
    let overlapping: [ScannedNetwork]
    /// A primary channel on the connected band with fewer audible neighbors than the current one; nil when none beats it.
    let quieterChannel: Int?

    init(tracked: [TrackedNetwork]) {
        let connected = tracked.first { $0.isActive && $0.network.isConnected }
        self.connected = connected
        guard let mine = connected?.network else {
            overlapping = []
            quieterChannel = nil
            return
        }
        let neighbors = tracked
            .filter { $0.isActive && $0.id != connected?.id }
            .map(\.network)
            .filter { !$0.isHidden && $0.band == mine.band }
        overlapping = neighbors
            .filter { $0.spectrumSpan.overlaps(mine.spectrumSpan) }
            .sorted { $0.rssi > $1.rssi }

        let audible = neighbors.filter { $0.rssi > Self.audibleNeighborRSSI }
        func crowding(_ network: ScannedNetwork) -> Int {
            audible.filter { $0.spectrumSpan.overlaps(network.spectrumSpan) }.count
        }
        let best = overlapping.isEmpty ? nil : Self.candidateChannels(on: mine.band)
            .map { (channel: $0, crowding: crowding(mine.moved(to: $0))) }
            .min { ($0.crowding, $0.channel) < ($1.crowding, $1.channel) }
        quieterChannel = best.flatMap { $0.crowding < crowding(mine) ? $0.channel : nil }
    }

    /// Primary channels worth suggesting: non-overlapping on 2.4 GHz, 20 MHz primaries on 5 GHz, PSC channels on 6 GHz.
    private static func candidateChannels(on band: Band) -> [Int] {
        switch band {
        case .ghz2_4: [1, 6, 11]
        case .ghz5: Array(stride(from: 36, through: 64, by: 4)) + Array(stride(from: 100, through: 144, by: 4)) + Array(stride(from: 149, through: 165, by: 4))
        case .ghz6: Array(stride(from: 5, through: 229, by: 16))
        }
    }

    var tier: SignalTier? { connected.map { SignalTier(rssi: $0.network.rssi) } }

    var headline: String {
        switch tier {
        case .good: "Your Wi-Fi is in good shape."
        case .fair: "Your Wi-Fi is okay."
        case .weak: "Your Wi-Fi signal is weak."
        case nil: "No Wi-Fi connection found."
        }
    }

    var sentence: String {
        guard let network = connected?.network, let tier else {
            return "Connect to a Wi-Fi network to see how it is doing."
        }
        let base = switch tier {
        case .good:
            (network.snr ?? 0) >= 25
                ? "\(network.ssid) has a strong signal and very little noise, so video calls and streaming should run smoothly."
                : "\(network.ssid) has a strong signal."
        case .fair: "\(network.ssid) has a usable signal. Moving closer to the router would help."
        case .weak: "\(network.ssid) is hard to hear from here. Moving closer to the router should help."
        }
        switch (network.band, tier) {
        case (.ghz2_4, .good), (.ghz2_4, .fair): return base + " For faster speeds, try your router's 5 GHz network."
        case (.ghz5, .weak), (.ghz6, .weak): return base + " 2.4 GHz reaches farther, if your router offers it."
        default: return base
        }
    }

    /// Names the band up front: non-technical users may not read the toolbar's band picker.
    var overlapHeadline: String {
        let band = connected.map { "You're on \($0.network.band.rawValue), and " } ?? ""
        let claim = switch overlapping.count {
        case 0: "your channel is clear."
        case 1: "one neighbor shares part of your channel."
        case let n: "\(n) neighbors share part of your channel."
        }
        return band.isEmpty ? claim.prefix(1).uppercased() + claim.dropFirst() : band + claim
    }

    var strongestOverlap: ScannedNetwork? { overlapping.first }

    var overlapIsWeak: Bool { (strongestOverlap?.rssi ?? .min) <= Self.weakNeighborRSSI }

    /// Nil only when not connected.
    var overlapSentence: String? {
        guard let other = strongestOverlap else {
            return connected.map { "You're on channel \($0.network.channelNumber) and no nearby network overlaps it." }
        }
        return overlapIsWeak
            ? "\(other.ssid) is on channel \(other.channelNumber) too, but at \(other.rssi) dBm it is too weak to slow you down."
            : "\(other.ssid) is on channel \(other.channelNumber) too and strong enough to compete for airtime."
    }

    var quieterSentence: String? {
        quieterChannel.map { "Channel \($0) is quieter. You can switch to it in your router's settings." }
    }
}
