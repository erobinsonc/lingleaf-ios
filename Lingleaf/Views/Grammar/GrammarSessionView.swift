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
    @State private var isAnswered = false
    @State private var isFinished = false
    @State private var wasNew = false
    @State private var started = false
    @State private var notSureRequest = 0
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
                    if isFinished {
                        result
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
        }
        .navigationTitle(rule.title.text(for: language.rawValue))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(tabBarIsHidden ? .hidden : .automatic, for: .tabBar)
        .modifier(PinnedBar(isPinned: !isInline) { bottomBar })
        .onAppear {
            guard !started else { return }
            started = true
            startRound()
        }
    }

    // MARK: A round

    private func startRound() {
        items = drawRound()
        // A round with nothing to ask (every item answered on this page) is not shown: back to the rule.
        if items.isEmpty {
            dismiss()
            return
        }
        index = 0
        rights = 0
        isAnswered = false
        isFinished = false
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

    /// "You got 2 of 3 right", the last-round line and the Practiced line are one heading for a screen reader.
    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("You got \(rights) of \(items.count) right").font(.title2.bold())
            if answeredToday >= GrammarPractice.dailyMax {
                Text("That was the last round for today.").font(.subheadline).foregroundStyle(Brand.secondaryText)
            }
            if becamePracticed {
                Label("This rule is now Practiced", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color("GrammarRight"))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($resultFocused)
    }

    private var hasAnotherRound: Bool {
        let size = GrammarPractice.roundSize(answeredToday: answeredToday)
        return size > 0 && !drawRound().isEmpty
    }

    // MARK: The buttons

    @ViewBuilder
    private var bottomBar: some View {
        Group {
            if isFinished {
                VStack(spacing: 10) {
                    if hasAnotherRound {
                        Button("Practice") { startRound() }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            .frame(maxWidth: .infinity)
                    }
                    Button("Back to the rule") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                }
            } else if isAnswered {
                // Two literals, not one conditional: a conditional would be a plain String and skip the catalog.
                if index + 1 < items.count {
                    Button("Next") { advance() }.buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                        .accessibilityIdentifier("grammar-next")
                } else {
                    Button("Finish") { advance() }.buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                        .accessibilityIdentifier("grammar-next")
                }
            } else if !items.isEmpty {
                // Beside where Next will be, so the learner's thumb stays put; the item itself has no such button.
                Button("Not sure") { notSureRequest += 1 }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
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
            DispatchQueue.main.async { resultFocused = true }
        }
    }
}
