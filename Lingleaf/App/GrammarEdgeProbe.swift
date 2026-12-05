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
    /// `-ui-testing-btn-pad<N>`: the overlay with the scroll's margin at 32 and N points of padding under the column.
    static let paddingTotal: CGFloat? = {
        #if DEBUG
        for argument in UITestMode.arguments where argument.hasPrefix("-ui-testing-btn-pad") {
            if let number = Double(argument.dropFirst("-ui-testing-btn-pad".count)) { return CGFloat(number) }
        }
        #endif
        return nil
    }()

    /// `-ui-testing-btn-ov<N>`: the overlay with a total bottom margin of N points (32 of clearance plus N - 32 of reserve).
    static let overlayTotal: CGFloat? = {
        #if DEBUG
        for argument in UITestMode.arguments where argument.hasPrefix("-ui-testing-btn-ov") {
            if let number = Double(argument.dropFirst("-ui-testing-btn-ov".count)) { return CGFloat(number) }
        }
        #endif
        return nil
    }()

    static let variant: String = {
        #if DEBUG
        for name in [
            "noshadow", "bar", "pinned", "nobutton", "hard", "clip", "overlay", "notabbar", "barhidden", "inline"
        ] where UITestMode.arguments.contains("-ui-testing-btn-" + name) { return name }
        #endif
        return "base"
    }()
}
