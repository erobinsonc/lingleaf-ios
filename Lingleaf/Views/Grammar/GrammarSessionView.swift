import SwiftUI
import LingleafCore

/// Try it / Practice (SPEC S22): a round of up to 3 items, one at a time, then the result. Each item is shown before it is
/// answered (`seen` + 1) and recorded when answered; an item never grades by typing. The round is drawn by the rule
/// page (`drawRound`), which knows the items kept out of this opening of the page. After an answer the view scrolls to
/// the why and the Next button, so both are in view whatever the text size.
struct GrammarSessionView: View {
    @Environment(GrammarModel.self) private var grammar
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    let rule: GrammarRule
    let language: GrammarLanguage
    let drawRound: () -> [PracticeItem]
    /// An item of this round was answered (the page keeps it out of the later rounds of this opening).
    let onAnswered: (String) -> Void

    @State private var items: [PracticeItem] = []
    @State private var index = 0
    @State private var rights = 0
    /// Right or wrong for each answered item of this round, in order (the result shows one mark per item).
    @State private var answers: [Bool] = []
    @State private var isAnswered = false
    @State private var isFinished = false
    @State private var wasNew = false
    @State private var started = false
    @State private var hasAnotherRound = false
    /// The next round, drawn once when a round ends: "Practice" asks exactly these items (a new draw would see the counts moved).
    @State private var nextRound: [PracticeItem] = []
    @State private var hasNothingToAsk = false
    @State private var notSureRequest = 0
    /// Rounds completed in this session: "Add to Review" is offered once, after the first (S22, S25).
    @State private var roundsCompleted = 0
    /// Whether this result offers Add to Review: decided when the first round ends, so that after a tap the same button
    /// stays and reads "Remove from Review" (S25) instead of disappearing.
    @State private var offersReview = false
    @State private var undo: UndoMessage?
    @AccessibilityFocusState private var resultFocused: Bool
    @AccessibilityFocusState private var questionFocused: Bool

    private static let endID = "grammar-session-end"

    private var isInline: Bool { typeSize.isAccessibilitySize || verticalSizeClass == .compact }
    private var tabBarIsHidden: Bool { horizontalSizeClass == .compact || verticalSizeClass == .compact }
    private var answeredToday: Int { grammar.progress.answeredToday(rule.id, today: grammar.today) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if hasNothingToAsk {
                        nothingToAsk
                    } else if isFinished {
                        result
                        // Its own element, outside the result card (which a screen reader reads as one heading).
                        if GrammarRelease.showsReviewState && offersReview {
                            ReviewToggleButton(rule: rule, language: language, undo: $undo)
                        }
                    } else if items.indices.contains(index) {
                        question(items[index], proxy: proxy)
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
        .navigationTitle(rule.title.text(for: language.rawValue))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(tabBarIsHidden ? .hidden : .automatic, for: .tabBar)
        .modifier(PinnedBar(isPinned: !isInline) { bottomBar })
        .undoMessage($undo)
        .onAppear {
            guard !started else { return }
            started = true
            startRound()
        }
    }

    // MARK: A round

    private func startRound(using drawn: [PracticeItem]? = nil) {
        items = drawn ?? drawRound()
        // The rule page offers a round only when there is something to ask; if not, a line says so instead of a silent exit.
        hasNothingToAsk = items.isEmpty
        if items.isEmpty { return }
        index = 0
        rights = 0
        answers = []
        isAnswered = false
        isFinished = false
        hasAnotherRound = false
        wasNew = grammar.progress.state(of: rule.id) == .new
        focusQuestion()
    }

    private func question(_ item: PracticeItem, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ProgressView(value: Double(index), total: Double(max(items.count, 1)))
                .accessibilityHidden(true)
            Text("\(index + 1) of \(items.count)")
                .font(.subheadline)
                .foregroundStyle(Brand.secondaryText)
                .accessibilityLabel(Text("Question \(index + 1) of \(items.count)"))
                .accessibilityFocused($questionFocused)
            GrammarItemView(
                item: item, language: language, notSureRequest: notSureRequest,
                seenBefore: grammar.progress[rule.id].items[item.id]?.seen ?? 0,
                onShown: { grammar.shown(rule, item: item) },
                onAnswered: { right in
                    grammar.answeredPractice(rule, item: item, right: right)
                    if right { rights += 1 }
                    answers.append(right)
                    isAnswered = true
                    onAnswered(item.id)
                    // The why and the Next button come into view once they are laid out (no animation).
                    Task { @MainActor in
                        await Task.yield()
                        proxy.scrollTo(Self.endID, anchor: .bottom)
                    }
                }
            )
            .id(item.id)
        }
    }

    private func focusQuestion() {
        DispatchQueue.main.async { questionFocused = true }
    }

    // MARK: The result

    private var becamePracticed: Bool { wasNew && grammar.progress.state(of: rule.id) == .practised }

    /// "You got 2 of 3 right", its guiding line, the last-round line and the Practiced line are one heading for a screen
    /// reader, on one card.
    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            if rights == items.count {
                Label { Text("You got \(rights) of \(items.count) right").font(.title2.bold()) } icon: {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Color("GrammarRight")).font(.title2)
                        .accessibilityHidden(true)
                }
            } else {
                Text("You got \(rights) of \(items.count) right").font(.title2.bold())
            }
            // One mark per item, in order; hidden from VoiceOver, which hears the count above.
            HStack(spacing: 6) {
                ForEach(Array(answers.enumerated()), id: \.offset) { _, right in
                    Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(Color(right ? "GrammarRight" : "GrammarWrong"))
                }
            }
            .font(.title3)
            .accessibilityHidden(true)
            if rights < items.count && answeredToday < GrammarPractice.dailyMax {
                Text("Read the rule again and try once more.").font(.body)
            }
            if answeredToday >= GrammarPractice.dailyMax {
                Text("That was the last round for today.").font(.subheadline).foregroundStyle(Brand.secondaryText)
            }
            if becamePracticed {
                Label("This rule is now Practiced", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color("GrammarRight"))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($resultFocused)
    }

    private var nothingToAsk: some View {
        Text("No questions are left for this rule right now. Go back to the rule, or try another one.")
            .foregroundStyle(Brand.secondaryText)
            .accessibilityFocused($questionFocused)
    }

    /// Whether another round can be drawn; worked out once when the round ends, not on every draw of the screen.
    private func updateHasAnotherRound() {
        let size = GrammarPractice.roundSize(answeredToday: answeredToday)
        nextRound = size > 0 ? drawRound() : []
        hasAnotherRound = !nextRound.isEmpty
    }

    // MARK: The buttons

    @ViewBuilder
    private var bottomBar: some View {
        Group {
            if hasNothingToAsk {
                Button("Back to the rule") { dismiss() }.modifier(GrammarSessionButton(isProminent: true))
            } else if isFinished {
                VStack(spacing: 10) {
                    Button("Back to the rule") { dismiss() }.modifier(GrammarSessionButton(isProminent: true))
                    if hasAnotherRound {
                        Button("Practice") { startRound(using: nextRound) }.modifier(GrammarSessionButton(isProminent: false))
                    }
                }
            } else if isAnswered {
                // Two literals, not one conditional: a conditional would be a plain String and skip the catalog.
                if index + 1 < items.count {
                    Button("Next") { advance() }.modifier(GrammarSessionButton(isProminent: true))
                        .accessibilityIdentifier("grammar-next")
                } else {
                    Button("Finish") { advance() }.modifier(GrammarSessionButton(isProminent: true))
                        .accessibilityIdentifier("grammar-next")
                }
            } else if !items.isEmpty {
                // Beside where Next will be, so the learner's thumb stays put; the item itself has no such button.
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
        if index + 1 < items.count {
            index += 1
            isAnswered = false
            focusQuestion()
        } else {
            isFinished = true
            roundsCompleted += 1
            offersReview = roundsCompleted == 1 && !grammar.progress[rule.id].inReview
            updateHasAnotherRound()
            DispatchQueue.main.async { resultFocused = true }
        }
    }
}
