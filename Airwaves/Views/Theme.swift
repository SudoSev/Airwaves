import AppKit
import SwiftUI

enum Theme {
    static let windowBackground = dynamic(0xFBFBFC, 0x0D1015)
    static let cardBackground = dynamic(0xFFFFFF, 0x141820)
    static let border = dynamic(0xE2E4E9, 0x262C36)
    static let warning = dynamic(0xB45309, 0xFBBF24)
    static let bannerBackground = dynamic(0xFEF3C7, 0xFBBF24, darkAlpha: 0.18)

    static func signalColor(for rssi: Int) -> Color {
        if rssi >= -60 { return dynamic(0x15803D, 0x34D399) }
        if rssi >= -75 { return dynamic(0xB45309, 0xFBBF24) }
        return dynamic(0xB91C1C, 0xF87171)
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

    private static func dynamic(_ light: UInt32, _ dark: UInt32, darkAlpha: CGFloat = 1) -> Color {
        func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
            NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha
            )
        }
        return Color(nsColor: NSColor(name: nil) {
            $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark, alpha: darkAlpha) : rgb(light)
        })
    }
}
