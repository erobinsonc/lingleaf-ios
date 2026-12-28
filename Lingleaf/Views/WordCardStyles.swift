import SwiftUI

/// The card's buttons on iOS 26: system glass (prominent for the primary action), so they
/// share the system's metrics and stay legible on the glass sheet. Before iOS 26, plain
/// buttons that draw their own background.
struct GlassButtonStyle: ViewModifier {
    var prominent = false
    var isOff = false

    func body(content: Content) -> some View {
        if #available(iOS 26, *), !isOff {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else {
            content.buttonStyle(.plain)
        }
    }
}

/// iOS 26, half-height card: the sheet is glass and the book shows through it, so the
/// content sits on one opaque panel, concentric with the sheet (glass is for controls,
/// not content). A UIKit colour on purpose: inside a glass sheet `.background` is the glass.
struct ContentPanel: ViewModifier {
    var enabled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *), enabled {
            content
                .background(Color(uiColor: .secondarySystemBackground), in: ConcentricRectangle())
                .padding(8)
        } else {
            content
        }
    }
}
