import SwiftUI
import LingleafCore

/// The words of rule Review (SPEC S25) that depend on a count: above 50 they say "50+" so a backlog doesn't discourage.
enum GrammarReviewLabels {
    static func due(_ count: Int) -> Text {
        count > GrammarReview.countCap ? Text("50+ exercises due") : Text("\(count) exercises due")
    }

    /// "4" or "50+", for the Words-tab row.
    static func short(_ count: Int) -> String { count > GrammarReview.countCap ? "50+" : "\(count)" }
}

/// The rule exercises due now for this learner, across every rule in Review.
@MainActor
func dueRuleExercises(_ grammar: GrammarModel, spanish: Bool) -> Int {
    GrammarReview.dueCount(grammar.grammar, progress: grammar.progress, today: grammar.today, spanish: spanish)
}

/// The card at the top of the Grammar tab, only when a rule exercise is due (S25): "Review rules", how many are due and
/// "Review now". A screen reader hears one element, the button: "Review rules, 4 exercises due, button" (the title and line
/// above it are said by the button, so they are hidden from it).
struct ReviewRulesCard: View {
    let count: Int
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Review rules").font(.headline)
                    GrammarReviewLabels.due(count).font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
            } icon: {
                Image(systemName: "lightbulb").foregroundStyle(Brand.ink)
            }
            .accessibilityHidden(true)
            // A button, not a link: in a list a NavigationLink loses the style's fill and leaves white text on the card.
            Button(action: open) {
                Text("Review now").frame(maxWidth: .infinity)
            }
            .modifier(GrammarSessionButton(isProminent: true))
            .accessibilityLabel(Text("Review rules"))
            .accessibilityValue(GrammarReviewLabels.due(count))
            // Voice Control: the words on the button, and the card's title.
            .accessibilityInputLabels([Text("Review now"), Text("Review rules")])
            .accessibilityIdentifier("grammar-review-card")
        }
        .padding(.vertical, 6)
    }
}

/// "Add to Review" / "Remove from Review" on a rule (S25), each with its message and Undo.
struct ReviewToggleButton: View {
    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    let rule: GrammarRule
    /// The language of the rule page: the message names the rule as the page's title shows it (S4: named as shown).
    let language: GrammarLanguage
    @Binding var undo: UndoMessage?

    var body: some View {
        let title = rule.title.text(for: language.rawValue)
        Group {
            if grammar.progress[rule.id].inReview {
                Button("Remove from Review") {
                    let before = grammar.removeFromReview(rule)
                    let text = String(localized: "“\(title)” removed from Review")
                    undo = UndoMessage(text: text, seconds: UndoMessage.saveSeconds) {
                        grammar.restore(rule.id, to: before)
                    }
                }
            } else {
                Button("Add to Review") {
                    let before = grammar.addToReview(rule)
                    let text = String(localized: "“\(title)” added to Review. Starts tomorrow.")
                    undo = UndoMessage(text: text, seconds: UndoMessage.saveSeconds) {
                        grammar.restore(rule.id, to: before)
                    }
                }
            }
        }
        .modifier(GrammarSessionButton(isProminent: false))
        .accessibilityIdentifier("grammar-review-toggle")
    }
}

/// A "Review rules" session (S25): at most 10 rule exercises, one at a time, never mixed with words. "Today" is fixed when
/// the session starts. A wrong answer comes back once, at least 3 cards later; the repeat is not one of the 10.
struct GrammarReviewSessionView: View {
    enum Origin { case words, grammar }

    @Environment(AppModel.self) private var model
    @Environment(GrammarModel.self) private var grammar
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    let origin: Origin

    @State private var cards: [GrammarReviewCard] = []
    @State private var index = 0
    @State private var today = 0
    /// The cards answered so far ("rule/item"), for the last pair of each rule's visit.
    @State private var answeredKeys: Set<String> = []
    @State private var isAnswered = false
    @State private var isFinished = false
    @State private var started = false
    @State private var notSureRequest = 0
    @AccessibilityFocusState private var questionFocused: Bool
    @AccessibilityFocusState private var resultFocused: Bool

    private static let endID = "grammar-review-end"

    private var isInline: Bool { typeSize.isAccessibilitySize || verticalSizeClass == .compact }
    private var spanish: Bool { model.spanishEligible }
    private var dueNow: Int {
        GrammarReview.dueCount(grammar.grammar, progress: grammar.progress, today: today, spanish: spanish)
    }
    private var tomorrow: Int {
        GrammarReview.tomorrowCount(grammar.grammar, progress: grammar.progress, today: today, spanish: spanish)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isFinished {
                        result
                    } else if cards.indices.contains(index) {
                        question(cards[index], proxy: proxy)
                    }
                    if isInline { bottomBar }
                    Color.clear.frame(height: 1).id(Self.endID)
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .grammarBottomClearance()
        }
        .navigationTitle(Text("Review rules"))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PinnedBar(isPinned: !isInline) { bottomBar })
        .onAppear {
            guard !started else { return }
            started = true
            start()
        }
    }

    private func start() {
        today = grammar.today
        cards = GrammarReview.session(grammar.grammar, progress: grammar.progress, today: today, spanish: spanish)
        answeredKeys = []
        index = 0
        isAnswered = false
        isFinished = cards.isEmpty
        if isFinished { focusResult() } else { focusQuestion() }
    }

    @ViewBuilder
    private func question(_ card: GrammarReviewCard, proxy: ScrollViewProxy) -> some View {
        if let rule = grammar.grammar.rule(id: card.ruleID), let item = rule.practice.first(where: { $0.id == card.itemID }) {
            VStack(alignment: .leading, spacing: 16) {
                ProgressView(value: Double(index), total: Double(max(cards.count, 1)))
                    .accessibilityHidden(true)
                Text("\(index + 1) of \(cards.count)")
                    .font(.subheadline)
                    .foregroundStyle(Brand.secondaryText)
                    .accessibilityLabel(Text("Exercise \(index + 1) of \(cards.count)"))
                    .accessibilityFocused($questionFocused)
                GrammarItemView(
                    item: item, language: model.grammarLanguage, notSureRequest: notSureRequest,
                    seenBefore: grammar.progress[rule.id].items[item.id]?.seen ?? 0,
                    onShown: { grammar.shown(rule, item: item) },
                    onAnswered: { right in
                        grammar.answeredReview(rule, item: item.id, right: right, today: today, spanish: spanish)
                        if !card.isRepeat {
                            answeredKeys.insert("\(rule.id)/\(item.id)")
                            grammar.visitedReview(rule.id, cards: cards, answered: answeredKeys)
                        }
                        if !right && !card.isRepeat {
                            let position = GrammarReview.repeatPosition(after: index, count: cards.count)
                            cards.insert(GrammarReviewCard(ruleID: card.ruleID, itemID: card.itemID, isRepeat: true), at: position)
                        }
                        isAnswered = true
                        Task { @MainActor in
                            await Task.yield()
                            proxy.scrollTo(Self.endID, anchor: .bottom)
                        }
                    }
                )
                .id(card.id)
            }
        }
    }

    /// "Done for now." with what is left today, or "Done for today."; and the exercises of tomorrow when there are any.
    private var result: some View {
        let now = dueNow
        let next = tomorrow
        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if now > 0 { Text("Done for now.") } else { Text("Done for today.") }
            }
            .font(.title2.bold())
            if now > GrammarReview.countCap {
                Text("50+ more due today.")
            } else if now > 0 {
                Text("\(now) more due today.")
            }
            if next > GrammarReview.countCap {
                Text("50+ exercises tomorrow.").foregroundStyle(Brand.secondaryText)
            } else if next > 0 {
                Text("\(next) exercises tomorrow.").foregroundStyle(Brand.secondaryText)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($resultFocused)
        .accessibilityIdentifier("grammar-review-result")
    }

    @ViewBuilder
    private var bottomBar: some View {
        Group {
            if isFinished {
                VStack(spacing: 10) {
                    // Two literals, not one conditional: a conditional would be a plain String and skip the catalog.
                    switch origin {
                    case .words: Button("Back to Words") { dismiss() }.modifier(GrammarSessionButton(isProminent: true))
                    case .grammar: Button("Back to Grammar") { dismiss() }.modifier(GrammarSessionButton(isProminent: true))
                    }
                    if dueNow > 0 {
                        Button("Keep going") { start() }.modifier(GrammarSessionButton(isProminent: false))
                    }
                }
            } else if isAnswered {
                if index + 1 < cards.count {
                    Button("Next") { advance() }.modifier(GrammarSessionButton(isProminent: true))
                        .accessibilityIdentifier("grammar-next")
                } else {
                    Button("Finish") { advance() }.modifier(GrammarSessionButton(isProminent: true))
                        .accessibilityIdentifier("grammar-next")
                }
            } else if !cards.isEmpty {
                Button("Not sure") { notSureRequest += 1 }
                    .modifier(GrammarSessionButton(isProminent: false))
                    .accessibilityIdentifier("grammar-not-sure")
            }
        }
        .padding(isInline ? 0 : 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("grammar-bottom-bar")
    }

    private func advance() {
        if index + 1 < cards.count {
            index += 1
            isAnswered = false
            focusQuestion()
        } else {
            isFinished = true
            focusResult()
        }
    }

    private func focusQuestion() { DispatchQueue.main.async { questionFocused = true } }
    private func focusResult() { DispatchQueue.main.async { resultFocused = true } }
}
