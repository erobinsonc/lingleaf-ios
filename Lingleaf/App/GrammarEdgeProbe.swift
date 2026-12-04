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
        } else if GrammarButtonProbe.variant == "hard", #available(iOS 26, *) {
            content.scrollEdgeEffectStyle(.hard, for: .bottom)
        } else if GrammarButtonProbe.variant == "clip" {
            // Diagnostic: nothing of the scrolling text is drawn outside the safe area (no text under the tab bar).
            GeometryReader { geometry in
                content.frame(width: geometry.size.width, height: geometry.size.height).clipped()
            }
        } else {
            content
        }
    }
}
#endif

/// The primary button's style: the system's prominent one; under the diagnostic's float variant, Liquid Glass.
struct GrammarPrimaryStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if DEBUG
        if GrammarFloat.isFloat, #available(iOS 26, *) {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
        #else
        content.buttonStyle(.borderedProminent)
        #endif
    }
}

enum GrammarFloat {
    #if DEBUG
    static let isFloat = UITestMode.arguments.contains("-ui-testing-edge-float")
    #else
    static let isFloat = false
    #endif

    /// A floating button hugs its label; the pinned bar is full width.
    static func floatWidth(_ isInline: Bool) -> CGFloat? { isFloat && !isInline ? nil : .infinity }
}

/// Diagnostic (PR 93): which look the floating action takes (`-ui-testing-btn-<variant>`).
enum GrammarButtonProbe {
    static let variant: String = {
        #if DEBUG
        for name in [
            "noshadow", "bar", "pinned", "nobutton", "hard", "clip", "overlay", "ov90", "ov80", "notabbar", "barhidden", "inline"
        ] where UITestMode.arguments.contains("-ui-testing-btn-" + name) { return name }
        #endif
        return "base"
    }()
}
