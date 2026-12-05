import SwiftUI
import LingleafCore

/// Where a push in the Grammar tab goes.
enum GrammarRoute: Hashable {
    case rule(String)
    case category(String)
    /// The irregular verbs, and one verb by its base.
    case verbs
    case verb(String)
}

/// Every content text of Grammar (a rule line, an example, a form) goes through here with the language it is written in,
/// so VoiceOver reads it with that language's voice: English sentences and forms are "en" even on a Spanish page, the Spanish
/// rule text and translations are "es" (SPEC S21). The language is marked on the text itself (`languageIdentifier` of the
/// attributed string); the locale of the environment does not change the voice. Whether VoiceOver switches voice for
/// each run is confirmed on the maintainer's iPhone (it cannot be tested in the simulator tests); this is the one place
/// to change if it needs another attribute.
struct LangText: View {
    let text: String
    let language: String

    init(_ text: String, language: String) {
        self.text = text
        self.language = language
    }

    var body: some View { Text(Self.attributed(text, language: language)) }

    /// `text` with its language marked, for a `Text` or an accessibility label.
    static func attributed(_ text: String, language: String) -> AttributedString {
        var result = AttributedString(text)
        result.languageIdentifier = language
        return result
    }
}

/// The words of Grammar that depend on a level or a state, in the language of the interface.
enum GrammarLabels {
    /// "A1" -> "Beginner" ...
    static func levelName(_ level: String) -> String {
        switch level {
        case "A1": String(localized: "Beginner")
        case "A2": String(localized: "Elementary")
        case "B1": String(localized: "Intermediate")
        case "B2": String(localized: "Upper intermediate")
        case "C1": String(localized: "Advanced")
        case "C2": String(localized: "Proficient")
        default: level
        }
    }

    /// "A1 · Beginner" (shown).
    static func level(_ level: String) -> String { "\(level) · \(levelName(level))" }

    /// "A1, Beginner" (read by VoiceOver: commas, no dot).
    static func levelSpoken(_ level: String) -> String { "\(level), \(levelName(level))" }

    /// What a screen reader says for a rule's state; the list draws nothing for New.
    static func state(_ state: RuleState) -> String {
        switch state {
        case .new: String(localized: "New")
        case .practised: String(localized: "Practiced")
        case .inReview: String(localized: "In Review")
        }
    }

    static func ruleCount(_ count: Int) -> String { String(localized: "\(count) rules") }
}

extension AppModel {
    /// The interface language the app runs in ("en" or "es"; any other falls back to English as the catalog does).
    var interfaceLanguage: String { Bundle.main.preferredLocalizations.first ?? "en" }

    /// The language of the rule text: the learner's choice, else the default (SPEC S21).
    var grammarLanguage: GrammarLanguage {
        GrammarLanguage.effective(
            setting: state.settings.grammarInSpanish, translationLanguage: targetLanguage, interfaceLanguage: interfaceLanguage
        )
    }

    /// An item with a Spanish text is drawn only for a learner whose translation or interface language is Spanish.
    var spanishEligible: Bool { targetLanguage == "es" || interfaceLanguage == "es" }

    /// The language of titles and chrome that exist in both languages (the interface's).
    var chromeLanguage: String { interfaceLanguage == "es" ? "es" : "en" }
}

/// A practice session pushed from a rule page.
struct GrammarRound: Hashable {
    let id = UUID()
}

/// Pins its content to the bottom edge, under the content's scroll edge: the system scroll-edge effect on iOS 26, a bar
/// material before it. When not pinned the bar is empty here (the caller places its content inline). The modifier is the
/// same either way: the scroll view keeps its identity (and its position) when the text size changes and the button moves
/// between the bar and the content.
struct PinnedBar<Bar: View>: ViewModifier {
    let isPinned: Bool
    @ViewBuilder let bar: () -> Bar

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.safeAreaBar(edge: .bottom) {
                if isPinned { bar() }
            }
        } else {
            content.safeAreaInset(edge: .bottom) {
                if isPinned { bar().background(.bar) }
            }
        }
    }
}

/// The rule page's pinned action. On iOS 26 it floats: an opaque capsule button in a plain bottom inset, so the only scroll-edge
/// effect near the text is the tab bar's own (a full-width `safeAreaBar` put a second, blurred strip over the last lines of
/// text: measured, 2.46:1 against 8.45:1 for a line 14 pt above it, and Apple's audit flagged it; PR 93). Before iOS 26 it is
/// the bar material as always. When not pinned (accessibility text sizes, landscape) the inset is empty: the caller places the
/// action inline. The modifier is the same either way, so the scroll view keeps its identity when the text size changes.
struct FloatingAction<Bar: View>: ViewModifier {
    let isPinned: Bool
    @ViewBuilder let bar: () -> Bar

    func body(content: Content) -> some View {
        if GrammarButtonProbe.variant == "pinned", #available(iOS 26, *) {
            content.safeAreaBar(edge: .bottom) { if isPinned { bar() } }
        } else if GrammarButtonProbe.variant == "barhidden", #available(iOS 26, *) {
            content.safeAreaBar(edge: .bottom) { if isPinned { bar().padding(.horizontal).padding(.bottom, 8) } }
                .scrollEdgeEffectHidden(true, for: .bottom)
        } else if let padding = GrammarButtonProbe.paddingTotal {
            content
                .environment(\.grammarFloatingPadding, isPinned ? padding : 0)
                .overlay(alignment: .bottom) { if isPinned { bar().padding(.horizontal).padding(.bottom, 8) } }
        } else if let total = GrammarButtonProbe.overlayTotal {
            content
                .environment(\.grammarFloatingReserve, isPinned ? total - 32 : 0)
                .overlay(alignment: .bottom) { if isPinned { bar().padding(.horizontal).padding(.bottom, 8) } }
        } else if GrammarButtonProbe.variant == "overlay" {
            content.contentMargins(.bottom, 80, for: .scrollContent)
                .overlay(alignment: .bottom) { if isPinned { bar().padding(.horizontal).padding(.bottom, 8) } }
        } else if GrammarButtonProbe.variant == "notabbar" {
            content.safeAreaInset(edge: .bottom) { if isPinned { bar().padding(.horizontal).padding(.bottom, 8) } }
                .toolbar(.hidden, for: .tabBar)
        } else if GrammarButtonProbe.variant == "nobutton" {
            content
        } else if #available(iOS 26, *) {
            content.safeAreaInset(edge: .bottom) {
                if isPinned { bar().padding(.horizontal).padding(.bottom, 8) }
            }
        } else {
            content.safeAreaInset(edge: .bottom) {
                if isPinned { bar().background(.bar) }
            }
        }
    }
}

/// How the rule page's action looks: the prominent system button with the brand tint (an opaque fill: the label's contrast does not
/// depend on what scrolls behind it, which Apple's audit cannot vouch for on glass), a capsule hugging its label while it floats
/// (iOS 26, pinned); full width otherwise (before iOS 26 and inline).
struct GrammarActionStyle: ViewModifier {
    let floats: Bool

    func body(content: Content) -> some View {
        if floats {
            switch GrammarButtonProbe.variant {
            case "noshadow":
                content.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
            case "bar":
                content.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
                    .padding(6).background(.bar, in: Capsule())
            default:
                content.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
            }
        } else {
            content.buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
        }
    }
}

/// The finished-today note and its button, which float on an opaque card (iOS 26, pinned): text needs a surface under it
/// that does not change with what scrolls behind.
struct GrammarFinishedCard: ViewModifier {
    let floats: Bool

    func body(content: Content) -> some View {
        if floats {
            content.padding(16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        } else {
            content
        }
    }
}

private struct GrammarFloatingReserveKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var grammarFloatingReserve: CGFloat {
        get { self[GrammarFloatingReserveKey.self] }
        set { self[GrammarFloatingReserveKey.self] = newValue }
    }
}

private struct GrammarFloatingPaddingKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var grammarFloatingPadding: CGFloat {
        get { self[GrammarFloatingPaddingKey.self] }
        set { self[GrammarFloatingPaddingKey.self] = newValue }
    }
}

/// The scrolling column's own bottom padding for a floating action (diagnostic).
struct GrammarFloatingPadding: ViewModifier {
    @Environment(\.grammarFloatingPadding) private var padding
    func body(content: Content) -> some View { content.padding(.bottom, padding) }
}

/// Room under the last line of a scrolling Grammar screen, so that text at rest after scrolling to the end is not under
/// the bottom bars' scroll-edge effect (blur): measured on the CI simulator, the effect dims text up to about 25 pt above the
/// bar and is faintly visible to 31 pt (`GrammarBottomClearanceTests`). It grows with the text size.
struct GrammarBottomClearance: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var clearance: CGFloat = 32
    @Environment(\.grammarFloatingReserve) private var floatingReserve

    func body(content: Content) -> some View {
        content.contentMargins(.bottom, clearance + floatingReserve, for: .scrollContent)
    }
}

extension View {
    func grammarBottomClearance() -> some View { modifier(GrammarBottomClearance()) }
}

/// What release 0.5.0 holds back for 0.5.1 (SPEC, Grammar tab): the code stays, the screens do not show it, and nothing stands
/// in its place. Review for rules, the word card's link to a verb page and "In your books" are not built in this change.
enum GrammarRelease {
    /// The verb page's "In sentences" and its Save word (S24).
    static let showsVerbSentences = false
}
