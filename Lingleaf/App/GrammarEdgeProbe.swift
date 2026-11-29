import SwiftUI

extension View {
    /// The secondary line of a Grammar screen (a rule's level in the list, the translation of an example): the brand's
    /// secondary text colour. Debug builds under a measurement launch argument draw it differently (`GrammarEdgeProbe`).
    func grammarSecondaryText() -> some View {
        #if DEBUG
        modifier(GrammarEdgeProbe.Secondary())
        #else
        foregroundStyle(Brand.secondaryText)
        #endif
    }

    /// Placed on the scrolling view of a Grammar screen. Release builds: nothing. Debug builds under
    /// `-ui-testing-edge-hidden`: the bottom scroll-edge effect is off (the measurement's reference).
    func grammarEdgeProbe() -> some View {
        #if DEBUG
        modifier(GrammarEdgeProbe.Edge())
        #else
        self
        #endif
    }
}

#if DEBUG
/// UI tests only (debug builds, launch arguments): what decides the contrast of text near the bottom bars, measured on
/// the Grammar screens by `GrammarEdgeProbeTests`. Without one of the arguments nothing differs from the release build.
enum GrammarEdgeProbe {
    enum Variant { case medium, primary, hidden }

    static let variant: Variant? = {
        let arguments = UITestMode.arguments
        if arguments.contains("-ui-testing-edge-medium") { return .medium }
        if arguments.contains("-ui-testing-edge-primary") { return .primary }
        if arguments.contains("-ui-testing-edge-hidden") { return .hidden }
        return nil
    }()

    struct Secondary: ViewModifier {
        func body(content: Content) -> some View {
            switch variant {
            case .medium: content.fontWeight(.medium).foregroundStyle(Brand.secondaryText)
            case .primary: content.foregroundStyle(.primary)
            default: content.foregroundStyle(Brand.secondaryText)
            }
        }
    }

    struct Edge: ViewModifier {
        func body(content: Content) -> some View {
            if variant == .hidden {
                if #available(iOS 26, *) { content.scrollEdgeEffectHidden(true, for: .bottom) } else { content }
            } else {
                content
            }
        }
    }
}
#endif
