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

    static let sky = Gradient(stops: [
        .init(color: dynamic(0x5AA9F0, 0x2A6FB8), location: 0),
        .init(color: dynamic(0x2B73C9, 0x1E5596), location: 0.08),
        .init(color: dynamic(0x2766BC, 0x173F73), location: 1),
    ])

    static let go = dynamic(0x2E9E5B, 0x34D399)
    static let stop = dynamic(0xC2655F, 0xF0948E) // muted red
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

    private static let paletteLight: [UInt32] = [
        0x2563EB, 0xD97706, 0x059669, 0xDB2777, 0x7C3AED, 0x0891B2, 0xDC2626, 0x65A30D,
        0xEA580C, 0x4F46E5, 0x0D9488, 0x9333EA, 0xB45309, 0x0369A1, 0xBE185D,
    ]
    private static let paletteDark: [UInt32] = [
        0x60A5FA, 0xFBBF24, 0x34D399, 0xF472B6, 0xA78BFA, 0x22D3EE, 0xF87171, 0xA3E635,
        0xFB923C, 0x818CF8, 0x2DD4BF, 0xC084FC, 0xFCD34D, 0x38BDF8, 0xF9A8D4,
    ]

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
