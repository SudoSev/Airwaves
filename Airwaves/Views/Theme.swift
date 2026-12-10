import AppKit
import SwiftUI

enum Theme {
    static let windowBackground = dynamic(0xF3F6FA, 0x0E1621)
    static let cardBackground = dynamic(0xFFFFFF, 0x162231)
    static let border = dynamic(0xCBD6E2, 0x26364A)
    static let ink = dynamic(0x10243A, 0xE6EEF8)
    static let secondaryInk = dynamic(0x4A6178, 0x9FB2C8)
    static let accent = dynamic(0x2B73C9, 0x5AA9F0)
    static let sidebarBackground = dynamic(0xE6EEF8, 0x101B28)
    static let warning = dynamic(0xB45309, 0xFBBF24)

    /// Header gradient by health: blue when good, amber when fair, slate when weak or unknown.
    static func sky(for tier: SignalTier?) -> Gradient {
        let colors = switch tier {
        case .good: [dynamic(0x5AA9F0, 0x2A6FB8), dynamic(0x2B73C9, 0x1E5596), dynamic(0x2766BC, 0x173F73)]
        case .fair: [dynamic(0xD69A3A, 0xB07A22), dynamic(0xA8701C, 0x7F5410), dynamic(0x8A5A12, 0x5E3E0A)]
        case .weak, nil: [dynamic(0x5B6B82, 0x4A596E), dynamic(0x3E4C61, 0x33404F), dynamic(0x2F3B4C, 0x252F3C)]
        }
        return Gradient(stops: [
            .init(color: colors[0], location: 0),
            .init(color: colors[1], location: 0.08),
            .init(color: colors[2], location: 1),
        ])
    }

    static let go = dynamic(0x2E9E5B, 0x34D399)
    static let stop = dynamic(0xB84A4F, 0xE5676F) // muted red, hue nudged toward crimson so it never reads orange
    static let neighborFill = dynamic(0xC9D7E8, 0x2A3B50)
    static let neighborStroke = dynamic(0x8FA6C1, 0x5C7592)
    static let overlap = Color(red: 0xB0 / 255, green: 0x7A / 255, blue: 0x1F / 255)

    static func signalColor(for rssi: Int) -> Color {
        switch SignalTier(rssi: rssi) {
        case .good: dynamic(0x276F44, 0x34D399)
        case .fair: dynamic(0x8F6212, 0xFBBF24)
        case .weak: dynamic(0xB0453A, 0xF87171)
        }
    }

    static func signalBars(for rssi: Int) -> Int {
        if rssi >= -55 { return 4 }
        if rssi >= -65 { return 3 }
        return rssi >= -75 ? 2 : 1
    }

    static func bandColor(for band: Band) -> Color {
        switch band {
        case .ghz2_4: return dynamic(0x2563EB, 0x60A5FA)
        case .ghz5:   return dynamic(0x7C3AED, 0xC4B5FD)
        case .ghz6:   return dynamic(0x0F766E, 0x5EEAD4)
        }
    }

    // White (slate in light mode, since white vanishes there), blue, green, yellow, red, orange.
    private static let paletteLight: [UInt32] = [0x475569, 0x2563EB, 0x16A34A, 0xCA8A04, 0xDC2626, 0xEA580C]
    private static let paletteDark: [UInt32] = [0xF1F5F9, 0x60A5FA, 0x4ADE80, 0xFACC15, 0xF87171, 0xFB923C]

    static func networkColor(for network: ScannedNetwork) -> Color {
        // djb2 over UTF-8: Swift's hashValue is randomized per launch, which would reshuffle colors.
        let hash = network.id.utf8.reduce(UInt32(5381)) { $0 &* 33 &+ UInt32($1) }
        let index = Int(hash % UInt32(paletteLight.count))
        return dynamic(paletteLight[index], paletteDark[index])
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        func rgb(_ hex: UInt32) -> NSColor {
            NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        }
        return Color(nsColor: NSColor(name: nil) {
            $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark) : rgb(light)
        })
    }
}
