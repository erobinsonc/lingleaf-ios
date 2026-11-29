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

    @ViewBuilder
    var body: some View {
        if GrammarSuspects.plainLang {
            Text(verbatim: text).environment(\.locale, Locale(identifier: language))
        } else {
            Text(Self.attributed(text, language: language))
        }
    }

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

/// Room under the last line of a scrolling Grammar screen, so that text at rest after scrolling to the end is not under
/// the bottom bars' scroll-edge effect (blur): measured on the CI simulator, the effect dims text up to about 25 pt above the
/// bar and is faintly visible to 31 pt (`GrammarBottomClearanceTests`). It grows with the text size.
struct GrammarBottomClearance: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var clearance: CGFloat = 32

    func body(content: Content) -> some View {
        content.contentMargins(.bottom, clearance, for: .scrollContent)
    }
}

extension View {
    func grammarBottomClearance() -> some View { modifier(GrammarBottomClearance()) }
}

/// Temporary, debug launch arguments only: put one change of the validators' commit back, to find which one breaks the
/// audit's Dynamic Type check on the rule page. Release builds: all false.
enum GrammarSuspects {
    #if DEBUG
    static let plainLang = UITestMode.arguments.contains("-ui-testing-suspect-plain-lang")
    static let segmentedAlways = UITestMode.arguments.contains("-ui-testing-suspect-segmented")
    static let barStaysPinned = UITestMode.arguments.contains("-ui-testing-suspect-pinned")
    #else
    static let plainLang = false
    static let segmentedAlways = false
    static let barStaysPinned = false
    #endif
}
