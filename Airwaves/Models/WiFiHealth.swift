import Foundation

enum SignalTier: Sendable {
    case good, fair, weak

    init(rssi: Int) {
        self = rssi >= -60 ? .good : rssi >= -75 ? .fair : .weak
    }
}

/// Plain-language verdict on the connected network, derived from the tracked networks.
struct WiFiHealth: Sendable {
    /// Neighbors weaker than this barely affect the connected network.
    static let weakNeighborRSSI = -70

    let connected: TrackedNetwork?
    /// Active, named networks on the connected band whose spectrum overlaps the connected one, strongest first.
    let overlapping: [ScannedNetwork]

    init(tracked: [TrackedNetwork]) {
        let connected = tracked.first { $0.isActive && $0.network.isConnected }
        self.connected = connected
        guard let mine = connected?.network else {
            overlapping = []
            return
        }
        overlapping = tracked
            .filter { $0.isActive && $0.id != connected?.id }
            .map(\.network)
            .filter { !$0.isHidden && $0.band == mine.band && $0.spectrumSpan.overlaps(mine.spectrumSpan) }
            .sorted { $0.rssi > $1.rssi }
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
        switch tier {
        case .good:
            return (network.snr ?? 0) >= 25
                ? "\(network.ssid) has a strong signal and very little noise, so video calls and streaming should run smoothly."
                : "\(network.ssid) has a strong signal."
        case .fair: return "\(network.ssid) has a usable signal. Moving closer to the router would help."
        case .weak: return "\(network.ssid) is hard to hear from here. Moving closer to the router should help."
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
}
