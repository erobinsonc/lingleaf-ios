import SwiftUI
import LingleafCore

/// One practice item (SPEC S22): the learner chooses before anything is shown (no answer, no colour), the options in the
/// shuffled order of `GrammarOptionOrder`; then why, in the language of the rule text: one sentence in a box, and a cross or
/// a check on the rows as well as a colour. An item is a `gap` (a sentence with one "___") or a `choose` (the instruction `ask`
/// and a visible stimulus `text`). "Not sure" counts as wrong and is asked for by the session (`notSureRequest`). Recording
/// the answer is the caller's: this view only says right or not.
struct GrammarItemView: View {
    let item: PracticeItem
    let language: GrammarLanguage
    /// The session's "Not sure" button counts this up.
    let notSureRequest: Int
    /// The item was shown (`seen` + 1), once, when it appears.
    let onShown: () -> Void
    /// The answer, once: whether it was right ("Not sure" is wrong).
    let onAnswered: (Bool) -> Void

    /// The order is fixed when the item is made: `seen` goes up when it is shown and must not reshuffle it.
    @State private var order: [Int]
    @State private var chosen: Int?
    @State private var isUnsure = false
    @State private var showsOthers = false
    @State private var hasShown = false
    @AccessibilityFocusState private var verdictFocused: Bool

    init(
        item: PracticeItem, language: GrammarLanguage, notSureRequest: Int = 0, seenBefore: Int,
        onShown: @escaping () -> Void, onAnswered: @escaping (Bool) -> Void
    ) {
        self.item = item
        self.language = language
        self.notSureRequest = notSureRequest
        self.onShown = onShown
        self.onAnswered = onAnswered
        _order = State(initialValue: GrammarOptionOrder.order(for: item, seen: seenBefore))
    }

    private var isAnswered: Bool { chosen != nil || isUnsure }
    private var isRight: Bool { chosen == item.answer }
    private var rule: String { language.rawValue }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            stimulus
            VStack(spacing: 12) {
                ForEach(order, id: \.self) { index in optionRow(index) }
            }
            if isAnswered { feedbackBlock }
        }
        .sensoryFeedback(.selection, trigger: chosen)
        .onAppear {
            guard !hasShown else { return }
            hasShown = true
            onShown()
        }
        .onChange(of: notSureRequest) { _, _ in answerUnsure() }
    }

    // MARK: The question

    @ViewBuilder
    private var stimulus: some View {
        switch item.kind {
        case .gap:
            // Answered, the sentence is filled with the right option, in bold.
            let sentence = isAnswered ? item.filled(with: item.answer) : (item.text ?? "")
            LangText(sentence, language: "en").font(.title3).fontWeight(isAnswered ? .bold : .regular)
        case .choose:
            if let ask = item.ask { LangText(ask.text(for: rule), language: rule).font(.headline) }
            if let text = item.text {
                // A sound item (-ed, -s): the word and Listen, before the learner answers (SPEC S22).
                HStack(spacing: 4) {
                    Text(LangText.attributed(text, language: item.textLang ?? "en", focus: item.focus)).font(.title3)
                    if item.listen { ListenButton(text: text, name: text) }
                }
            }
        }
    }

    private func optionText(_ index: Int) -> String {
        item.options[index] == "(nothing)" ? String(localized: "(nothing)") : item.options[index]
    }

    // MARK: The options

    @ViewBuilder
    private func optionRow(_ index: Int) -> some View {
        if isAnswered {
            answeredRow(index)
        } else {
            Button { choose(index) } label: {
                HStack {
                    LangText(optionText(index), language: "en").font(.body)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("grammar-option-\(index)")
        }
    }

    /// Why an option that was not the answer is not (shown under it once the learner asks, after a right answer). After a
    /// wrong answer the one box explains the option that was chosen; the others are not explained (the error is said once).
    private func note(_ index: Int) -> String? {
        let isOther = index != chosen && index != item.answer
        return isOther && isRight && showsOthers ? feedback(index) : nil
    }

    /// After an answer the options are plain rows, not disabled controls: a check marks the right one, a cross the chosen
    /// wrong one (never the colour alone); a screen reader hears "Your answer" or "Right answer" as the row's value.
    private func answeredRow(_ index: Int) -> some View {
        let isChosen = chosen == index
        let isAnswer = index == item.answer
        let note = note(index)
        let spoken: String = isChosen ? (isAnswer ? String(localized: "Your answer, right") : String(localized: "Your answer"))
            : (isAnswer ? String(localized: "Right answer") : (note ?? ""))
        return HStack(alignment: .top, spacing: 10) {
            if isAnswer || isChosen {
                Image(systemName: isAnswer ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(Color(isAnswer ? "GrammarRight" : "GrammarWrong"))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                LangText(optionText(index), language: "en").font(.body)
                if let note { LangText(note, language: rule).font(.footnote).foregroundStyle(Brand.secondaryText) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LangText.attributed(optionText(index), language: "en")))
        .accessibilityValue(isChosen || isAnswer ? Text(verbatim: spoken) : Text(LangText.attributed(spoken, language: rule)))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func choose(_ index: Int) {
        guard !isAnswered else { return }
        chosen = index
        onAnswered(index == item.answer)
        focusVerdict()
    }

    private func answerUnsure() {
        guard !isAnswered else { return }
        isUnsure = true
        onAnswered(false)
        focusVerdict()
    }

    private func focusVerdict() {
        // The block appears with the answer: focus moves to it once it is there.
        DispatchQueue.main.async { verdictFocused = true }
    }

    // MARK: Why

    private func feedback(_ index: Int) -> String { item.feedback[index].text(for: rule) }

    /// One sentence of why, in the language of the rule text: for a right answer why it is right, for a wrong one why that
    /// option is not (the right one shows on its row and in the filled sentence), for "Not sure" why the right one is. No
    /// prefix is drawn; a screen reader says "Right", "Not quite" or "That's okay" first.
    private var feedbackBlock: some View {
        let why = isUnsure || isRight ? feedback(item.answer) : feedback(chosen ?? item.answer)
        let spokenStart = isUnsure ? String(localized: "That's okay.")
            : (isRight ? String(localized: "Right.") : String(localized: "Not quite."))
        let spoken = AttributedString(spokenStart + " ") + LangText.attributed(why, language: rule)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isRight ? "checkmark.circle.fill" : (isUnsure ? "info.circle.fill" : "xmark.circle.fill"))
                    .foregroundStyle(isRight ? Color("GrammarRight") : (isUnsure ? Brand.secondaryText : Color("GrammarWrong")))
                    .accessibilityHidden(true)
                LangText(why, language: rule)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken))
            .accessibilityIdentifier("grammar-feedback")
            .accessibilityFocused($verdictFocused)
            if isRight {
                Button { showsOthers.toggle() } label: {
                    Label("Why not the others?", systemImage: showsOthers ? "chevron.up" : "chevron.down")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityValue(showsOthers ? Text("expanded") : Text("collapsed"))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((isRight ? Color("GrammarRight") : (isUnsure ? Color.secondary : Color("GrammarWrong"))).opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 12))
    }
}
