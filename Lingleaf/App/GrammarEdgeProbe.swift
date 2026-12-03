import SwiftUI

extension View {
    /// Diagnostic (temporary): debug builds under `-ui-testing-edge-hidden` switch the bottom scroll-edge effect off on the
    /// Grammar list and the rule page. Release builds and every other run: nothing.
    func grammarEdgeProbe() -> some View {
        #if DEBUG
        modifier(GrammarEdgeProbe())
        #else
        self
        #endif
    }
}

#if DEBUG
struct GrammarEdgeProbe: ViewModifier {
    static let hidden = UITestMode.arguments.contains("-ui-testing-edge-hidden")

    func body(content: Content) -> some View {
        if Self.hidden, #available(iOS 26, *) {
            content.scrollEdgeEffectHidden(true, for: .bottom)
        } else {
            content
        }
    }
}
#endif
