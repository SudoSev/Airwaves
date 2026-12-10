import SwiftUI

/// Full-width gradient band shared by every tool: headline and sentence on the left (40%), a proof panel on the right.
struct SkyHeader<Accessory: View, Panel: View>: View {
    let tier: SignalTier?
    let headline: String
    let sentence: String
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let panel: Panel

    var body: some View {
        SplitRow {
            VStack(alignment: .leading, spacing: 12) {
                Text(headline).font(.system(size: 34, weight: .semibold))
                Text(sentence).font(.system(size: 14)).opacity(0.92)
                accessory
            }
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
        } right: {
            panel
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(height: 236)
        .background(LinearGradient(gradient: Theme.sky(for: tier), startPoint: .top, endPoint: .bottom))
    }
}

/// White outlined button for use on the sky gradient.
struct SkyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(.white, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension View {
    /// Page-ground panel used below the sky header.
    func panelBackground() -> some View {
        background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
    }
}
